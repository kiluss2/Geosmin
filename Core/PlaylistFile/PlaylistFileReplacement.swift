import Foundation

/// Puts other tracks in the place of files a playlist names. Only the lines that point at
/// exactly those files change; every other entry stays as written, without being looked up,
/// so this is safe while the library is being scanned. Foundation only.
enum PlaylistFileReplacement {
    /// - Parameter replacements: the track to write for each absolute path. One that already
    ///   has a line keeps it, and the line it would replace is dropped.
    /// - Returns: the file's new bytes, or nil when no line names any of the paths.
    static func apply(
        _ replacements: [String: PlaylistLibraryTrack],
        to file: Data,
        fileExtension: String,
        playlistDirectory: String
    ) -> Data? {
        let tracksByKey = Dictionary(replacements.map { (key($0.key), $0.value) }) { first, _ in first }
        var document = M3UDocument.parse(file)
        let keys = document.items.map { item -> String? in
            guard !PlaylistPath.isStream(item.location) else { return nil }
            return PlaylistPath.candidates(for: item.location, playlistDirectory: playlistDirectory).first.map(key)
        }

        var present = Set(keys.compactMap { $0 })
        var isChanged = false
        document.items = zip(document.items, keys).compactMap { item, itemKey in
            guard let itemKey, let track = tracksByKey[itemKey] else { return item }
            isChanged = true
            guard present.insert(key(track.path)).inserted else { return nil }
            return M3UDocument.Item(
                location: PlaylistPath.relative(from: playlistDirectory, to: track.path) ?? track.path,
                info: PlaylistFilePlan.infoLine(for: track),
                replacing: item
            )
        }
        return isChanged ? document.serialized(fileExtension: fileExtension) : nil
    }

    private static func key(_ path: String) -> String {
        PlaylistPath.normalized(path).lowercased()
    }
}
