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
