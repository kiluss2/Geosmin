import Foundation

/// A library track, reduced to what resolving a playlist entry needs.
struct PlaylistLibraryTrack: Equatable {
    let id: Int64
    /// Absolute path of the file.
    let path: String
    let title: String
    let artist: String
    let duration: Double
    let trackNumber: Int?
    let discNumber: Int?

    var fileName: String { path.split(separator: "/").last.map(String.init) ?? path }
    var folder: String { path.split(separator: "/").dropLast().reduce(into: "") { $0 += "/" + $1 } }
}

/// The library as a playlist entry is looked up in it: by path, by the end of a path, by
/// file name, by folder and by name. Paths compare without regard to letter case or the
/// Unicode form they were written in. Foundation only.
struct PlaylistLibraryIndex {
    let tracks: [PlaylistLibraryTrack]

    private let byID: [Int64: PlaylistLibraryTrack]
    private let byPath: [String: Int64]
    /// Keyed by the last two or more path components.
    private let byPathEnd: [String: [Int64]]
    private let byFileName: [String: [Int64]]
    private let byFolder: [String: [Int64]]
    /// Normalized titles and file names without their track numbers.
    private let names: Set<String>

    init(tracks: [PlaylistLibraryTrack]) {
        self.tracks = tracks

        var byID: [Int64: PlaylistLibraryTrack] = [:]
        var byPath: [String: Int64] = [:]
        var byPathEnd: [String: [Int64]] = [:]
        var byFileName: [String: [Int64]] = [:]
        var byFolder: [String: [Int64]] = [:]
        var names = Set<String>()

        for track in tracks {
            byID[track.id] = track
            byPath[Self.key(track.path)] = track.id
            byFileName[Self.key(track.fileName), default: []].append(track.id)
            byFolder[Self.key(track.folder), default: []].append(track.id)

            let components = Self.key(track.path).split(separator: "/")
            if components.count >= 2 {
                for count in 2...components.count {
                    byPathEnd[components.suffix(count).joined(separator: "/"), default: []].append(track.id)
                }
            }

            names.formUnion(Self.names(title: track.title, location: track.path))
        }

        self.byID = byID
        self.byPath = byPath
        self.byPathEnd = byPathEnd
        self.byFileName = byFileName
        self.byFolder = byFolder
        self.names = names
    }

    var isEmpty: Bool { tracks.isEmpty }

    func track(id: Int64) -> PlaylistLibraryTrack? { byID[id] }

    func track(atPath path: String) -> PlaylistLibraryTrack? {
        byPath[Self.key(path)].flatMap { byID[$0] }
    }

    /// Tracks whose path ends with all of `components`; at least two are needed.
    func tracks(endingWith components: [String]) -> [PlaylistLibraryTrack] {
        guard components.count >= 2 else { return [] }
        return (byPathEnd[Self.key(components.joined(separator: "/"))] ?? []).compactMap { byID[$0] }
    }

    func tracks(named fileName: String) -> [PlaylistLibraryTrack] {
        (byFileName[Self.key(fileName)] ?? []).compactMap { byID[$0] }
    }

    func tracks(inFolder folder: String) -> [PlaylistLibraryTrack] {
        (byFolder[Self.key(folder)] ?? []).compactMap { byID[$0] }
    }

    /// The single library folder whose last two path components, or else whose name, match
    /// those of `folder`; nil when none or several do. Finds an album that kept its name
    /// but moved to another drive or root.
    func folder(endingLike folder: String) -> String? {
        let wanted = Self.key(folder).split(separator: "/")
        for count in [2, 1] where wanted.count >= count {
            let hits = byFolder.keys.filter { $0.split(separator: "/").suffix(count) == wanted.suffix(count) }
            if hits.count == 1 { return hits[0] }
            if hits.count > 1 { return nil }
        }
        return nil
    }

    /// Whether some library track carries one of these names as its title or as its file
    /// name without the track number.
    func hasTrack(namedLikeAnyOf candidates: Set<String>) -> Bool {
        !names.isDisjoint(with: candidates)
    }

    /// The names a track or entry may be known by: its title, the part after "Artist - ",
    /// and its file name without extension and track number.
    static func names(title: String?, location: String) -> Set<String> {
        let stem = M3UTrackMatcher.stem(of: location)
        var names = [M3UTrackMatcher.leadingNumbering(in: stem)?.rest ?? stem]
        if let title {
            names.append(title)
            if let range = title.range(of: " - ") {
                names.append(String(title[range.upperBound...]))
            }
        }
        return Set(names.map(M3UTrackMatcher.normalize).filter { !$0.isEmpty })
    }

    private static func key(_ path: String) -> String {
        PlaylistPath.normalized(path).lowercased()
    }
}
