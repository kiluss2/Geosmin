import Foundation

/// What became of one playlist entry.
enum PlaylistEntryState: Equatable {
    /// It is this library track. `moved`: the entry did not point at the track's file, so
    /// the file was moved or renamed since the playlist was written.
    case resolved(trackID: Int64, moved: Bool)
    /// The app cannot be sure; the entry stays in the file exactly as written.
    case held(HoldReason)
    /// No file and nothing like it in the library.
    case gone
    /// It is a track an earlier entry of the same playlist already is.
    case duplicate

    enum HoldReason: Equatable {
        /// Several tracks could be it, or a track elsewhere carries its name.
        case ambiguous
        /// The file is there, but the library does not hold it.
        case existsOutsideLibrary
        /// The app may not look where the entry points.
        case cannotVerify
        /// An address to stream from.
        case notAFile
        /// It would be gone, but the library cannot be trusted to be whole right now.
        case libraryIncomplete
        /// Its path is not UTF-8, so the name it was looked up by may not be its real one.
        case unknownEncoding
    }
}

/// Decides, for every entry of a playlist file, which library track it is. Foundation only.
enum PlaylistEntryResolver {
    /// An `#EXTINF` length further than this from a track's is a different recording.
    private static let contradictingDurationGap = 5.0

    /// - Parameters:
    ///   - libraryComplete: false while a music folder is unreachable or the library is
    ///     empty; nothing is then reported gone.
    ///   - fileExists: whether a file is at an absolute path, or nil when the app is not
    ///     allowed to look there.
    static func resolve(
        _ items: [M3UDocument.Item],
        playlistDirectory: String,
        library: PlaylistLibraryIndex,
        libraryComplete: Bool,
        fileExists: (String) -> Bool?
    ) -> [PlaylistEntryState] {
        var states: [PlaylistEntryState?] = Array(repeating: nil, count: items.count)
        var foundByPathEnd: [Int: PathEndMatch] = [:]

        for (index, item) in items.enumerated() {
            if PlaylistPath.isStream(item.location) {
                states[index] = .held(.notAFile)
            } else if let track = trackAtPath(of: item, playlistDirectory: playlistDirectory, library: library) {
                states[index] = .resolved(trackID: track.id, moved: false)
            } else if isOnDisk(item, playlistDirectory: playlistDirectory, fileExists: fileExists) {
                // The file is where the entry says and the library does not hold it (yet):
                // a track that merely carries its name elsewhere is another file.
                states[index] = .held(.existsOutsideLibrary)
            } else if let match = trackAtPathEnd(of: item, library: library) {
                foundByPathEnd[index] = match
            }
        }

        // Entries written on another machine share the folders that machine put above the
        // music. An entry found under different folders than most is a file that moved.
        let usualRoots = Dictionary(grouping: foundByPathEnd.values, by: \.roots)
            .max { $0.value.count < $1.value.count }?.key
        for (index, match) in foundByPathEnd {
            states[index] = .resolved(trackID: match.track.id, moved: match.roots != usualRoots)
        }

        // A file found once by its name is the same file in a new place.
        for index in items.indices where states[index] == nil {
            let item = items[index]
            let sameName = library.tracks(named: fileName(of: item))
            if sameName.count == 1, !contradicts(item, sameName[0]) {
                states[index] = .resolved(trackID: sameName[0].id, moved: true)
            }
        }

        matchRenamed(items, into: &states, playlistDirectory: playlistDirectory, library: library)

        for index in items.indices where states[index] == nil {
            states[index] = unresolvedState(
                of: items[index],
                playlistDirectory: playlistDirectory,
                library: library,
                libraryComplete: libraryComplete,
                fileExists: fileExists
            )
        }

        return markingDuplicates(states.map { $0 ?? .gone }, libraryComplete: libraryComplete)
    }

    // MARK: - Private

    /// A track found by the end of an entry's path, with the folders above the shared end
    /// on each side: the entry's machine and this one.
    private struct PathEndMatch {
        let track: PlaylistLibraryTrack
        let roots: [String]
    }

    private static func trackAtPath(
        of item: M3UDocument.Item,
        playlistDirectory: String,
        library: PlaylistLibraryIndex
    ) -> PlaylistLibraryTrack? {
        for path in PlaylistPath.candidates(for: item.location, playlistDirectory: playlistDirectory) {
            if let track = library.track(atPath: path) { return track }
        }
        return nil
    }

    private static func isOnDisk(_ item: M3UDocument.Item, playlistDirectory: String, fileExists: (String) -> Bool?) -> Bool {
        PlaylistPath.candidates(for: item.location, playlistDirectory: playlistDirectory).contains { fileExists($0) == true }
    }

    /// The only track whose path ends as the entry's does, for an entry written on another
    /// machine. The file name and one folder at least must agree, and the entry's length
    /// must not contradict the track's.
    private static func trackAtPathEnd(of item: M3UDocument.Item, library: PlaylistLibraryIndex) -> PathEndMatch? {
        let components = PlaylistPath.components(of: item.location)
        guard components.count >= 2 else { return nil }

        for count in stride(from: components.count, through: 2, by: -1) {
            let tracks = library.tracks(endingWith: Array(components.suffix(count)))
            guard !tracks.isEmpty else { continue }
            guard tracks.count == 1, !contradicts(item, tracks[0]) else { return nil }

            let entryRoot = components.dropLast(count).joined(separator: "/")
            let trackRoot = tracks[0].path.split(separator: "/").dropLast(count).joined(separator: "/")
            return PathEndMatch(track: tracks[0], roots: [entryRoot.lowercased(), trackRoot.lowercased()])
        }
        return nil
    }

    /// Entries still unresolved are matched, folder by folder, to the tracks now in the
    /// folder they point to, by the rules of `M3UTrackMatcher`: an album whose files were
    /// renamed. Tracks another entry already is are not offered.
    private static func matchRenamed(
        _ items: [M3UDocument.Item],
        into states: inout [PlaylistEntryState?],
        playlistDirectory: String,
        library: PlaylistLibraryIndex
    ) {
        var taken = Set<Int64>()
        for case .resolved(let trackID, _)? in states {
            taken.insert(trackID)
        }

        var indexesByFolder: [String: [Int]] = [:]
        for index in items.indices where states[index] == nil {
            guard let path = PlaylistPath.candidates(for: items[index].location, playlistDirectory: playlistDirectory).first else { continue }
            let folder = path.split(separator: "/").dropLast().reduce(into: "") { $0 += "/" + $1 }
            indexesByFolder[folder, default: []].append(index)
        }

        for (folder, indexes) in indexesByFolder {
            var candidates = library.tracks(inFolder: folder)
            if candidates.isEmpty, let alike = library.folder(endingLike: folder) {
                candidates = library.tracks(inFolder: alike)
            }
            candidates.removeAll { taken.contains($0.id) }
            guard !candidates.isEmpty else { continue }

            let pairs = M3UTrackMatcher.match(
                indexes.map { M3UTrackMatcher.Entry(location: items[$0].location, duration: items[$0].duration, title: items[$0].title) },
                to: candidates.map {
                    M3UTrackMatcher.Candidate(
                        filename: $0.fileName,
                        title: $0.title,
                        trackNumber: $0.trackNumber,
                        discNumber: $0.discNumber,
                        duration: $0.duration
                    )
                }
            )
            for (position, candidateIndex) in pairs {
                states[indexes[position]] = .resolved(trackID: candidates[candidateIndex].id, moved: true)
            }
        }
    }

    private static func unresolvedState(
        of item: M3UDocument.Item,
        playlistDirectory: String,
        library: PlaylistLibraryIndex,
        libraryComplete: Bool,
        fileExists: (String) -> Bool?
    ) -> PlaylistEntryState {
        // Whatever was looked up above was a reading of bytes in an encoding nobody stated.
        if item.hasUnknownEncoding { return .held(.unknownEncoding) }

        let names = PlaylistLibraryIndex.names(title: item.title, location: item.location)
        if !library.tracks(named: fileName(of: item)).isEmpty || library.hasTrack(namedLikeAnyOf: names) {
            return .held(.ambiguous)
        }

        // The first candidate is the entry as written; the others are guesses at what it
        // may mean on this Mac, which count only when a file is really there.
        let answers = PlaylistPath.candidates(for: item.location, playlistDirectory: playlistDirectory).map(fileExists)
        if answers.contains(true) { return .held(.existsOutsideLibrary) }
        if let asWritten = answers.first, asWritten == nil { return .held(.cannotVerify) }
        return libraryComplete ? .gone : .held(.libraryIncomplete)
    }

    /// The first entry for a track keeps the place; later ones are duplicates. While the
    /// library is incomplete, a later entry found only by a guess is kept instead: the track
    /// it really is may be in the part of the library that is missing.
    private static func markingDuplicates(_ states: [PlaylistEntryState], libraryComplete: Bool) -> [PlaylistEntryState] {
        var seen = Set<Int64>()
        return states.map { state in
            guard case .resolved(let trackID, let moved) = state else { return state }
            if seen.insert(trackID).inserted { return state }
            return moved && !libraryComplete ? .held(.libraryIncomplete) : .duplicate
        }
    }

    private static func fileName(of item: M3UDocument.Item) -> String {
        PlaylistPath.components(of: item.location).last ?? item.location
    }

    private static func contradicts(_ item: M3UDocument.Item, _ track: PlaylistLibraryTrack) -> Bool {
        guard let duration = item.duration, track.duration > 0 else { return false }
        return abs(duration - track.duration) > contradictingDurationGap
    }
}
