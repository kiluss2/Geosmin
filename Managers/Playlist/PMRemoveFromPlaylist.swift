//
// PlaylistManager class extension
//
// Removing tracks from a regular playlist so that Edit > Undo (⌘Z) can take it back: the
// tracks return to the positions they had. Redo removes them again.
//

import AppKit
import Foundation

extension PlaylistManager {
    /// Tracks taken out of a playlist, kept for Undo.
    struct RemovedPlaylistTracks {
        let playlistID: UUID
        let tracks: [Track]
        /// Where each of them sat in the playlist.
        let places: [PlaylistOrder.Removed]
        /// When each of them was added to it, by track id.
        let datesAdded: [Int64: Date]
    }

    /// Removes the tracks from a regular playlist and offers the removal to Edit > Undo.
    @MainActor
    func removeFromPlaylist(_ tracks: [Track], playlistID: UUID) {
        guard let database = libraryManager?.databaseManager,
              playlists.contains(where: { $0.id == playlistID && $0.type == .regular }) else { return }

        let entries = database.playlistEntries(playlistID)
        let places = PlaylistOrder.places(of: Set(tracks.compactMap(\.trackId)), in: entries.map(\.trackId))
        let placed = Set(places.map(\.trackID))
        let removed = RemovedPlaylistTracks(
            playlistID: playlistID,
            tracks: tracks.filter { $0.trackId.map(placed.contains) ?? false },
            places: places,
            datesAdded: Dictionary(
                entries.filter { placed.contains($0.trackId) }.map { ($0.trackId, $0.dateAdded) }
            ) { first, _ in first }
        )
        // A playlist whose file cannot be reached refuses the removal: nothing to take back.
        if !removed.tracks.isEmpty, !folderSync.isLocked(playlistID) {
            registerUndo(for: removed)
        }
        runPlaylistEdit { await $0.removeTracksFromPlaylist(tracks: tracks, playlistID: playlistID) }
    }

    // MARK: - Undo

    /// Registers on the main window's undo manager, which Edit > Undo (⌘Z) reaches
    /// from anywhere in that window.
    @MainActor
    private func registerUndo(for removed: RemovedPlaylistTracks) {
        guard let undoManager = WindowManager.shared.mainWindow?.undoManager else { return }
        undoManager.registerUndo(withTarget: self) { manager in
            MainActor.assumeIsolated {
                // Redo must be registered while the undo runs, before the async put-back.
                undoManager.registerUndo(withTarget: manager) { manager in
                    MainActor.assumeIsolated { manager.removeAgain(removed) }
                }
                undoManager.setActionName(String(localized: "Remove from Playlist"))
                manager.runPlaylistEdit { await $0.putBack(removed) }
            }
        }
        undoManager.setActionName(String(localized: "Remove from Playlist"))
    }

    /// Redo. The places recorded by the first removal still hold: Undo put the tracks back there.
    @MainActor
    private func removeAgain(_ removed: RemovedPlaylistTracks) {
        registerUndo(for: removed)
        runPlaylistEdit { await $0.removeTracksFromPlaylist(tracks: removed.tracks, playlistID: removed.playlistID) }
    }

    private func putBack(_ removed: RemovedPlaylistTracks) async {
        guard let database = libraryManager?.databaseManager,
              playlists.contains(where: { $0.id == removed.playlistID }) else { return }

        let current = database.playlistEntries(removed.playlistID).map(\.trackId)
        let present = Set(current)
        // A track that left the library meanwhile cannot return; one that is back already stays put.
        let inLibrary = database.libraryTrackIDs(among: removed.places.map(\.trackID))
        let places = removed.places.filter { inLibrary.contains($0.trackID) && !present.contains($0.trackID) }
        guard !places.isEmpty else { return }

        let returning = Set(places.map(\.trackID))
        let tracks = removed.tracks.filter { $0.trackId.map(returning.contains) ?? false }
        let order = PlaylistOrder.restoring(places, into: current)

        if await isFileBacked(removed.playlistID) {
            // One announcement is enough when the file cannot be reached.
            guard await folderSync.apply(.add(tracks.compactMap(\.trackId)), to: removed.playlistID) else { return }
            _ = await folderSync.apply(.reorder(order), to: removed.playlistID, announcingFailure: false)
        } else {
            await addTracksToPlaylist(tracks: tracks, playlistID: removed.playlistID)
            await applyPlaylistTrackOrder(playlistID: removed.playlistID, orderedTrackIds: order)
        }

        // A playlist sorted by date added lists a track by that date, not by its position.
        await database.setPlaylistDatesAdded(
            removed.datesAdded.filter { returning.contains($0.key) },
            playlistID: removed.playlistID
        )
        await MainActor.run {
            guard let index = playlists.firstIndex(where: { $0.id == removed.playlistID }),
                  !playlists[index].tracks.isEmpty else { return }
            playlists[index].tracks = database.loadTracksForPlaylist(removed.playlistID)
        }
    }

    /// Runs undoable playlist edits one after another, in the order they were asked for, so
    /// that a quick Undo then Redo cannot overtake each other.
    @MainActor
    private func runPlaylistEdit(_ edit: @escaping (PlaylistManager) async -> Void) {
        let previous = pendingPlaylistEdit
        pendingPlaylistEdit = Task { [self] in
            await previous?.value
            await edit(self)
        }
    }
}
