//
// DatabaseManager class extension
//
// Storage for playlist folders and the links between playlists and the files they mirror.
// The tables belong to this fork alone; nothing here alters a table upstream owns.
//

import Foundation
import GRDB

extension DatabaseManager {
    // MARK: - Playlist Folders

    func playlistFolders() -> [PlaylistFolder] {
        do {
            return try dbQueue.read { db in
                try PlaylistFolder.order(PlaylistFolder.Columns.dateAdded).fetchAll(db)
            }
        } catch {
            Logger.error("Failed to load playlist folders: \(error)")
            return []
        }
    }

    /// Adds the folder, or refreshes the bookmark of one already added.
    func addPlaylistFolder(path: String, bookmarkData: Data?) throws -> PlaylistFolder {
        try dbQueue.write { db in
            if var existing = try PlaylistFolder.filter(PlaylistFolder.Columns.path == path).fetchOne(db) {
                existing.bookmarkData = bookmarkData
                try existing.update(db)
                return existing
            }
            var folder = PlaylistFolder(path: path, bookmarkData: bookmarkData)
            try folder.insert(db)
            return folder
        }
    }

    /// Records where the folder now is and the bookmark that reaches it.
    func updatePlaylistFolder(id: Int64, path: String, bookmarkData: Data) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE playlist_folders SET path = ?, bookmark_data = ? WHERE id = ?",
                arguments: [path, bookmarkData, id]
            )
        }
    }

    /// Forgets the folder and its links. The playlists stay, as ordinary playlists.
    func removePlaylistFolder(id: Int64) throws {
        _ = try dbQueue.write { db in
            try PlaylistFolder.deleteOne(db, key: id)
        }
    }

    // MARK: - Links

    func playlistFileLinks() -> [PlaylistFileLink] {
        do {
            return try dbQueue.read { db in try PlaylistFileLink.fetchAll(db) }
        } catch {
            Logger.error("Failed to load playlist file links: \(error)")
            return []
        }
    }

    func savePlaylistFileLink(_ link: PlaylistFileLink) throws {
        try dbQueue.write { db in try link.save(db) }
    }

    func deletePlaylistFileLink(playlistID: UUID) throws {
        _ = try dbQueue.write { db in
            try PlaylistFileLink.deleteOne(db, key: playlistID.uuidString)
        }
    }

    // MARK: - Playlist Contents

    /// Makes the playlist exactly these tracks in this order, in one write. Rows that stay
    /// keep their date added. Returns false when the playlist already was that.
    @discardableResult
    func replacePlaylistTracks(playlistID: UUID, trackIDs: [Int64]) throws -> Bool {
        try dbQueue.write { db in
            let pid = playlistID.uuidString
            let existing = try PlaylistTrack
                .filter(PlaylistTrack.Columns.playlistId == pid)
                .order(PlaylistTrack.Columns.position)
                .fetchAll(db)
            guard existing.map(\.trackId) != trackIDs else { return false }

            let datesByTrack = Dictionary(existing.map { ($0.trackId, $0.dateAdded) }) { first, _ in first }
            try PlaylistTrack.filter(PlaylistTrack.Columns.playlistId == pid).deleteAll(db)

            let now = Date()
            var added = 0
            let rows = trackIDs.enumerated().map { position, trackID in
                let date = datesByTrack[trackID] ?? now.addingTimeInterval(TimeInterval(added))
                if datesByTrack[trackID] == nil { added += 1 }
                return PlaylistTrack(playlistId: pid, trackId: trackID, position: position, dateAdded: date)
            }
            if !rows.isEmpty {
                try PlaylistTrack.insertMany(rows, db: db)
            }
            try db.execute(
                sql: "UPDATE playlists SET date_modified = ? WHERE id = ?",
                arguments: [now, pid]
            )
            return true
        }
    }

    // MARK: - Library As Playlist Files See It

    /// Every library track, reduced to what resolving playlist entries needs. Duplicates the
    /// user chose to hide are still files a playlist may point at, so they are included.
    func tracksForPlaylistFiles() -> [PlaylistLibraryTrack] {
        do {
            return try dbQueue.read { db in
                try Row.fetchAll(db, sql: Self.playlistFileTrackQuery).map(Self.playlistFileTrack)
            }
        } catch {
            Logger.error("Failed to fetch tracks for playlist files: \(error)")
            return []
        }
    }

    /// One library track as playlist files see it.
    func trackForPlaylistFiles(id: Int64) -> PlaylistLibraryTrack? {
        do {
            return try dbQueue.read { db in
                try Row.fetchOne(db, sql: Self.playlistFileTrackQuery + " WHERE id = ?", arguments: [id])
                    .map(Self.playlistFileTrack)
            }
        } catch {
            Logger.error("Failed to fetch track \(id) for playlist files: \(error)")
            return nil
        }
    }

    private static let playlistFileTrackQuery =
        "SELECT id, path, title, artist, duration, track_number, disc_number FROM tracks"

    private static func playlistFileTrack(_ row: Row) -> PlaylistLibraryTrack {
        let artist: String = row["artist"] ?? ""
        return PlaylistLibraryTrack(
            id: row["id"],
            path: row["path"],
            title: row["title"] ?? "",
            // The library's stand-in for a missing tag says nothing in a playlist.
            artist: artist == LibraryFilterType.artists.unknownPlaceholder ? "" : artist,
            duration: row["duration"] ?? 0,
            trackNumber: row["track_number"],
            discNumber: row["disc_number"]
        )
    }

    /// Changes whenever a track is added, removed or moved.
    func playlistLibraryRevision() -> String {
        do {
            return try dbQueue.read { db in
                try String.fetchOne(db, sql: """
                    SELECT COUNT(*) || '-' || IFNULL(MAX(id), 0) || '-' || IFNULL(SUM(LENGTH(path)), 0) FROM tracks
                    """) ?? ""
            }
        } catch {
            return ""
        }
    }
}
