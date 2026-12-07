//
// DatabaseManager class extension
//
// A playlist's order and dates added, for putting removed tracks back where they were.
//

import Foundation
import GRDB

extension DatabaseManager {
    /// A playlist's entries, top to bottom, each with the date it was added.
    func playlistEntries(_ playlistID: UUID) -> [PlaylistTrack] {
        do {
            return try dbQueue.read { db in
                try PlaylistTrack
                    .filter(PlaylistTrack.Columns.playlistId == playlistID.uuidString)
                    .order(PlaylistTrack.Columns.position)
                    .fetchAll(db)
            }
        } catch {
            Logger.error("Failed to read the entries of playlist \(playlistID): \(error)")
            return []
        }
    }

    /// Gives tracks of a playlist the dates they were added on, by track id. A playlist
    /// sorted by date added then shows them where they were.
    func setPlaylistDatesAdded(_ dates: [Int64: Date], playlistID: UUID) async {
        do {
            try await dbQueue.write { db in
                for (trackID, date) in dates {
                    try PlaylistTrack
                        .filter(PlaylistTrack.Columns.playlistId == playlistID.uuidString)
                        .filter(PlaylistTrack.Columns.trackId == trackID)
                        .updateAll(db, PlaylistTrack.Columns.dateAdded.set(to: date))
                }
            }
        } catch {
            Logger.error("Failed to restore dates added in playlist \(playlistID): \(error)")
        }
    }

    /// Which of `trackIDs` are still tracks of the library.
    func libraryTrackIDs(among trackIDs: [Int64]) -> Set<Int64> {
        do {
            return try dbQueue.read { db in
                try Track
                    .select(Track.Columns.trackId, as: Int64.self)
                    .filter(trackIDs.contains(Track.Columns.trackId))
                    .fetchSet(db)
            }
        } catch {
            Logger.error("Failed to check tracks against the library: \(error)")
            return []
        }
    }
}
