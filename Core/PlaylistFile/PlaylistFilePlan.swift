import Foundation

/// What a playlist file should contain, worked out from the file as it is on disk, the
/// library, and at most one edit the user made in the app. Foundation only.
struct PlaylistFilePlan {
    /// A file losing more than this share of its entries, and more than
    /// `unquestionedRemovals` of them, is not repaired without the user's word.
    static let questionableGoneShare = 0.2
    static let unquestionedRemovals = 5

    /// The bytes the file should hold.
    let data: Data
    /// The playlist: library tracks in file order.
    let trackIDs: [Int64]
    let report: PlaylistFileReport

    /// - Parameters:
    ///   - edit: a change made in the app, applied on top of what the file holds now.
    ///   - confirmedRemoval: the user agreed to a removal that `needsConfirmation` asked about.
    static func make(
        file: Data,
        fileExtension: String,
        playlistDirectory: String,
        library: PlaylistLibraryIndex,
        libraryComplete: Bool,
        fileExists: (String) -> Bool?,
        edit: PlaylistFileEdit?,
        confirmedRemoval: Bool
    ) -> PlaylistFilePlan {
        var document = M3UDocument.parse(file)
        let states = PlaylistEntryResolver.resolve(
            document.items,
            playlistDirectory: playlistDirectory,
            library: library,
            libraryComplete: libraryComplete,
            fileExists: fileExists
        )

        var report = PlaylistFileReport()
        let goneCount = states.count { $0 == .gone }
        report.needsConfirmation = !confirmedRemoval
            && goneCount > unquestionedRemovals
            && Double(goneCount) > questionableGoneShare * Double(states.count)

        var sequence = Sequence()
        var movedTracks = Set<Int64>()
        for (item, state) in zip(document.items, states) {
            switch state {
            case .resolved(let trackID, let moved):
                sequence.groups.append(Group(trackID: trackID, item: item))
                if moved { movedTracks.insert(trackID) }
            case .held:
                sequence.hold(item)
                report.held.append(item.location)
            case .gone:
                report.removed.append(item.location)
                if report.needsConfirmation { sequence.hold(item) }
            case .duplicate:
                report.duplicates.append(item.location)
            }
        }

        if let edit {
            sequence.apply(edit, library: library)
        }

        var items = sequence.top
        for group in sequence.groups {
            guard let track = library.track(id: group.trackID) else { continue }
            let relative = PlaylistPath.relative(from: playlistDirectory, to: track.path)
            let location = relative ?? track.path
            if relative == nil { report.notPortable.append(track.path) }
            if movedTracks.contains(track.id), let old = group.item {
                report.relinked.append(PlaylistFileReport.Relink(from: old.location, to: location))
            }

            let info = infoLine(for: track)
            items.append(group.item.map { M3UDocument.Item(location: location, info: info, replacing: $0) }
                ?? M3UDocument.Item(location: location, info: info))
            items.append(contentsOf: group.followers)
        }

        document.items = items
        return PlaylistFilePlan(
            data: document.serialized(fileExtension: fileExtension),
            trackIDs: sequence.groups.map(\.trackID).filter { library.track(id: $0) != nil },
            report: report
        )
    }

    // MARK: - Private

    /// A track of the playlist with the held entries that sit below it in the file. They
    /// follow it through a reorder and move up to its neighbour when it leaves.
    private struct Group {
        let trackID: Int64
        /// The entry the track came from; nil for a track the app added.
        var item: M3UDocument.Item?
        var followers: [M3UDocument.Item] = []
    }

    private struct Sequence {
        /// Held entries above the first track.
        var top: [M3UDocument.Item] = []
        var groups: [Group] = []

        mutating func hold(_ item: M3UDocument.Item) {
            if groups.isEmpty {
                top.append(item)
            } else {
                groups[groups.count - 1].followers.append(item)
            }
        }

        mutating func apply(_ edit: PlaylistFileEdit, library: PlaylistLibraryIndex) {
            switch edit {
            case .add(let trackIDs):
                for trackID in trackIDs where library.track(id: trackID) != nil && !contains(trackID) {
                    groups.append(Group(trackID: trackID))
                }

            case .remove(let trackIDs):
                remove { trackIDs.contains($0) }

            case .reorder(let trackIDs):
                let named = trackIDs.compactMap { trackID in groups.first { $0.trackID == trackID } }
                let namedIDs = Set(named.map(\.trackID))
                groups = named + groups.filter { !namedIDs.contains($0.trackID) }

            case .replaceAll(let trackIDs):
                let wanted = Set(trackIDs)
                remove { !wanted.contains($0) }
                var seen = Set<Int64>()
                groups = trackIDs.compactMap { trackID in
                    guard seen.insert(trackID).inserted, library.track(id: trackID) != nil else { return nil }
                    return groups.first { $0.trackID == trackID } ?? Group(trackID: trackID)
                }

            case .insert(let trackID, let position):
                guard library.track(id: trackID) != nil, !contains(trackID) else { return }
                groups.insert(Group(trackID: trackID), at: min(max(position, 0), groups.count))
            }
        }

        private func contains(_ trackID: Int64) -> Bool {
            groups.contains { $0.trackID == trackID }
        }

        /// Drops the matching tracks; the held entries below each move up to the track
        /// above, or to the top of the file.
        private mutating func remove(where shouldRemove: (Int64) -> Bool) {
            var kept: [Group] = []
            for group in groups {
                if !shouldRemove(group.trackID) {
                    kept.append(group)
                } else if kept.isEmpty {
                    top.append(contentsOf: group.followers)
                } else {
                    kept[kept.count - 1].followers.append(contentsOf: group.followers)
                }
            }
            groups = kept
        }
    }

    /// `#EXTINF:<whole seconds>,<artist> - <title>`; -1 seconds when the length is unknown.
    private static func infoLine(for track: PlaylistLibraryTrack) -> String {
        let seconds = track.duration > 0 ? Int(track.duration) : -1
        let name = track.artist.isEmpty ? track.title : "\(track.artist) - \(track.title)"
        return "\(M3UDocument.infoPrefix)\(seconds),\(name)"
    }
}
