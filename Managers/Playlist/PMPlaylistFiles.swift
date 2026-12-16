//
// PlaylistManager class extension
//
// What `PlaylistFolderSync` and the file-backed paths of the playlist edits share: changes to
// the app's own copy of a playlist that do not touch its file. The file is changed first, by
// the sync engine; these then bring the app in step.
//

import Foundation

extension PlaylistManager {
    /// Whether the playlist mirrors a file in a playlist folder.
    func isFileBacked(_ playlistID: UUID) async -> Bool {
        await MainActor.run { folderSync.isLinked(playlistID) }
    }

    /// Puts the copies that took the place of removed tracks into the playlist files too. A
    /// file that cannot be reached now is left to the sync that next reaches it.
    func replaceInPlaylistFiles(_ standIns: [TrackStandIn]) async {
        guard let databaseManager = libraryManager?.databaseManager else { return }
        var replacements: [String: [String: PlaylistLibraryTrack]] = [:]
        for standIn in standIns where !standIn.playlistIDs.isEmpty {
            guard let copy = databaseManager.trackForPlaylistFiles(id: standIn.copyID) else { continue }
            for playlistID in standIn.playlistIDs {
                replacements[playlistID, default: [:]][standIn.removedPath] = copy
            }
        }
        for (id, tracksByPath) in replacements {
            guard let playlistID = UUID(uuidString: id), await isFileBacked(playlistID) else { continue }
            if await !folderSync.replaceEntries(tracksByPath, in: playlistID) {
                Logger.warning("The file of playlist \(id) still names \(tracksByPath.count) removed tracks")
            }
        }
    }

    /// Reads the tracks of these playlists again where they are loaded. Smart playlists follow
    /// the library by themselves.
    @MainActor
    func reloadLoadedTracks(ofPlaylists ids: Set<String>) {
        guard let databaseManager = libraryManager?.databaseManager else { return }
        for index in playlists.indices
            where ids.contains(playlists[index].id.uuidString) && !playlists[index].tracks.isEmpty {
            playlists[index].tracks = databaseManager.loadTracksForPlaylist(playlists[index].id)
            playlists[index].trackCount = playlists[index].tracks.count
        }
    }

    /// How the sidebar marks the playlist.
    func fileMark(for playlistID: UUID) -> PlaylistFileMark {
        guard folderSync.isLinked(playlistID) else { return .none }
        return folderSync.isLocked(playlistID) ? .locked : .linked
    }

    /// What deleting the playlist does, for the confirmation.
    func deletionWarning(for playlist: Playlist) -> String {
        let name = DefaultPlaylists.displayName(for: playlist)
        guard let fileName = folderSync.fileName(of: playlist.id) else {
            return String(localized: "Are you sure you want to delete \"\(name)\"? This action cannot be undone.")
        }
        return String(localized: "Are you sure you want to delete \"\(name)\"? Its playlist file “\(fileName)” will be moved to the Trash.")
    }

    /// Creates an empty regular playlist and waits until it is stored, so a file link can
    /// refer to it.
    @MainActor
    func createPlaylistInApp(named name: String) async -> Playlist? {
        guard let dbManager = libraryManager?.databaseManager else { return nil }
        var playlist = Playlist(name: name, tracks: [])
        playlist.sortOrder = nextUserPlaylistSortOrder()
        do {
            try await dbManager.savePlaylistAsync(playlist)
        } catch {
            Logger.error("Failed to save playlist '\(name)': \(error)")
            return nil
        }
        playlists.append(playlist)
        return playlist
    }

    /// Removes the playlist from the app and its pins. Its file, if it has one, is not touched.
    func deletePlaylistInApp(_ playlistID: UUID) {
        playlists.removeAll { $0.id == playlistID }

        Task {
            do {
                await handlePlaylistDeletionForPinnedItems(playlistID)
                if let dbManager = libraryManager?.databaseManager {
                    try await dbManager.deletePlaylist(playlistID)
                }
            } catch {
                Logger.error("Failed to delete playlist from database: \(error)")
            }
        }
    }

    /// Renames the playlist in the app and on its pin. Its file, if it has one, is not touched.
    func renamePlaylistInApp(_ playlistID: UUID, to newName: String) {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }),
              playlists[index].name != newName else { return }

        var updatedPlaylist = playlists[index]
        updatedPlaylist.name = newName
        updatedPlaylist.dateModified = Date()
        playlists[index] = updatedPlaylist

        Task {
            do {
                guard let dbManager = libraryManager?.databaseManager else { return }
                try await dbManager.updatePlaylistMetadata(updatedPlaylist)

                if let pinnedIndex = libraryManager?.pinnedItems.firstIndex(where: {
                    $0.itemType == .playlist && $0.playlistId == playlistID
                }) {
                    await MainActor.run {
                        libraryManager?.pinnedItems[pinnedIndex].displayName = newName
                    }
                }
            } catch {
                Logger.error("Failed to save renamed playlist: \(error)")
            }
        }
    }
}
