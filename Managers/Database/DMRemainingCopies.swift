//
// DatabaseManager class extension
//
// When a track leaves the library while another copy of the song stays, that copy takes its
// place in playlists and gets its favorite, play count and last played date. Copies are the
// tracks `detectAndMarkDuplicates` put in one group.
//

import Foundation
import GRDB

/// The copy that took the place of a track leaving the library.
struct TrackStandIn {
    /// The part of a track the user made, not the file.
    struct UserData {
        let isFavorite: Bool
        let playCount: Int
        let lastPlayedDate: Date?
    }

    let removedPath: String
    let copyID: Int64
    /// Finds the copy again after an Undo gave it a new row.
    let copyPath: String
    /// The playlists, by id, that held the removed track.
    let playlistIDs: [String]
    /// Those of them where the copy now has its place. In the others the copy already was.
    let replacedIn: Set<String>
    let given: UserData
    /// What the copy had before, kept for Undo.
    let previous: UserData
}

extension DatabaseManager {
    /// Whether another copy of the track would take its place.
    func hasOtherCopy(ofTrackId trackId: Int64) -> Bool {
        do {
            return try dbQueue.read { db in try self.bestCopy(ofTrackId: trackId, excluding: [trackId], in: db) != nil }
        } catch {
            Logger.error("Failed to look for copies of track \(trackId): \(error)")
            return false
        }
    }

    /// Gives what the user attached to these tracks to the best copy that stays. To be called
    /// before the tracks' rows are deleted. Tracks without a copy, or with nothing to give,
    /// are left alone.
    func handOverToRemainingCopies(_ trackIds: [Int64]) async throws -> [TrackStandIn] {
        let leaving = Set(trackIds)
        return try await dbQueue.write { db in
            var handovers: [(trackId: Int64, copyId: Int64, given: TrackStandIn.UserData, entries: [PlaylistTrack])] = []
            for trackId in trackIds {
                guard let given = try self.userData(ofTrackId: trackId, in: db) else { continue }
                let entries = try PlaylistTrack.filter(PlaylistTrack.Columns.trackId == trackId).fetchAll(db)
                guard !entries.isEmpty || given.isFavorite || given.playCount > 0 || given.lastPlayedDate != nil,
                      let copyId = try self.bestCopy(ofTrackId: trackId, excluding: leaving, in: db) else { continue }
                handovers.append((trackId, copyId, given, entries))
            }

            // By position, so that of two tracks with one copy the first gives it its place.
            let copies = Dictionary(uniqueKeysWithValues: handovers.map { ($0.trackId, $0.copyId) })
            var replacedIn: [Int64: Set<String>] = [:]
            for entry in handovers.flatMap(\.entries).sorted(by: { $0.position < $1.position }) {
                // Ignored where the copy already has a place: the deletion drops the other.
                try db.execute(
                    sql: "UPDATE OR IGNORE playlist_tracks SET track_id = ? WHERE playlist_id = ? AND track_id = ?",
                    arguments: [copies[entry.trackId], entry.playlistId, entry.trackId]
                )
                if db.changesCount > 0 { replacedIn[entry.trackId, default: []].insert(entry.playlistId) }
            }

            var standIns: [TrackStandIn] = []
            for (trackId, copyId, given, entries) in handovers {
                guard let previous = try self.userData(ofTrackId: copyId, in: db),
                      let removedPath = try self.path(ofTrackId: trackId, in: db),
                      let copyPath = try self.path(ofTrackId: copyId, in: db) else { continue }
                try self.setUserData(
                    TrackStandIn.UserData(
                        isFavorite: previous.isFavorite || given.isFavorite,
                        playCount: previous.playCount + given.playCount,
                        lastPlayedDate: [previous.lastPlayedDate, given.lastPlayedDate].compactMap { $0 }.max()
                    ),
                    ofTrackId: copyId,
                    in: db
                )
                // Given once: a deletion that fails is tried again by the next scan.
                try self.setUserData(
                    TrackStandIn.UserData(isFavorite: false, playCount: 0, lastPlayedDate: nil),
                    ofTrackId: trackId,
                    in: db
                )
                standIns.append(TrackStandIn(
                    removedPath: removedPath,
                    copyID: copyId,
                    copyPath: copyPath,
                    playlistIDs: entries.map(\.playlistId),
                    replacedIn: replacedIn[trackId] ?? [],
                    given: given,
                    previous: previous
                ))
            }
            if !standIns.isEmpty {
                Logger.info("\(standIns.count) removed tracks were replaced by another copy")
            }
            return standIns
        }
    }

    /// Takes back from the copy what it was given, keeping what was added to it since, and
    /// puts the restored track back where the copy stood in for it.
    /// - Returns: the playlists, by id, where the track has its place again.
    func takeBack(_ standIn: TrackStandIn, for restoredId: Int64, entries: [PlaylistTrack], in db: Database) throws -> Set<String> {
        // The copy may have been trashed and put back since, under a new id.
        guard let copyId = try Int64.fetchOne(
            db, sql: "SELECT id FROM tracks WHERE path = ?", arguments: [standIn.copyPath]
        ) else { return [] }

        if let current = try userData(ofTrackId: copyId, in: db) {
            let merged = [standIn.previous.lastPlayedDate, standIn.given.lastPlayedDate].compactMap { $0 }.max()
            let wasPlayedSince = current.lastPlayedDate != merged
            try setUserData(
                TrackStandIn.UserData(
                    isFavorite: current.isFavorite && (standIn.previous.isFavorite || !standIn.given.isFavorite),
                    playCount: max(current.playCount - standIn.given.playCount, 0),
                    lastPlayedDate: wasPlayedSince ? current.lastPlayedDate : standIn.previous.lastPlayedDate
                ),
                ofTrackId: copyId,
                in: db
            )
        }

        var returned = Set<String>()
        for entry in entries where standIn.replacedIn.contains(entry.playlistId) {
            try db.execute(
                sql: "UPDATE playlist_tracks SET track_id = ?, date_added = ? WHERE playlist_id = ? AND track_id = ?",
                arguments: [restoredId, entry.dateAdded, entry.playlistId, copyId]
            )
            if db.changesCount > 0 { returned.insert(entry.playlistId) }
        }
        return returned
    }

    // MARK: - Private

    /// The copy duplicate detection will show once the leaving tracks are gone. One whose file
    /// is missing is no copy; one in a music folder that cannot be reached now, such as an
    /// unplugged drive, counts only when there is no other.
    private func bestCopy(ofTrackId trackId: Int64, excluding leaving: Set<Int64>, in db: Database) throws -> Int64? {
        guard let group = try String.fetchOne(
            db, sql: "SELECT duplicate_group_id FROM tracks WHERE id = ?", arguments: [trackId]
        ) else { return nil }

        let copies = try FullTrack
            .filter(FullTrack.Columns.duplicateGroupId == group)
            .order(FullTrack.Columns.trackId)
            .fetchAll(db)
            .filter { copy in copy.trackId.map { !leaving.contains($0) } ?? false }
            .sorted { $0.qualityScore > $1.qualityScore }

        let fileManager = FileManager.default
        if let present = copies.first(where: { fileManager.fileExists(atPath: $0.url.path) }) {
            return present.trackId
        }
        return try copies.first { copy in
            let folder = try String.fetchOne(
                db, sql: "SELECT path FROM folders WHERE id = ?", arguments: [copy.folderId]
            )
            return folder.map { !fileManager.fileExists(atPath: $0) } ?? false
        }?.trackId
    }

    private func path(ofTrackId trackId: Int64, in db: Database) throws -> String? {
        try String.fetchOne(db, sql: "SELECT path FROM tracks WHERE id = ?", arguments: [trackId])
    }

    private func userData(ofTrackId trackId: Int64, in db: Database) throws -> TrackStandIn.UserData? {
        try Row.fetchOne(
            db,
            sql: "SELECT is_favorite, play_count, last_played_date FROM tracks WHERE id = ?",
            arguments: [trackId]
        ).map { row in
            TrackStandIn.UserData(
                isFavorite: row["is_favorite"],
                playCount: row["play_count"],
                lastPlayedDate: row["last_played_date"]
            )
        }
    }

    private func setUserData(_ data: TrackStandIn.UserData, ofTrackId trackId: Int64, in db: Database) throws {
        try db.execute(
            sql: "UPDATE tracks SET is_favorite = ?, play_count = ?, last_played_date = ? WHERE id = ?",
            arguments: [data.isFavorite, data.playCount, data.lastPlayedDate, trackId]
        )
    }
}
