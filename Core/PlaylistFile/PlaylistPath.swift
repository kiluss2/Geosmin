import Foundation

/// Reads the path styles playlists are written in, and writes the one every device reads.
/// Text only: nothing here touches the file system. Foundation only.
enum PlaylistPath {
    /// Absolute paths an entry may mean on this Mac, most likely first.
    static func candidates(for location: String, playlistDirectory: String) -> [String] {
        let path = cleaned(location)

        if isWindowsDrivePath(path) {
            let withoutDrive = String(path.dropFirst(2))
            return [withoutDrive, "/Volumes" + withoutDrive].map(standardized)
        }

        guard path.hasPrefix("/") else {
            return [standardized(playlistDirectory + "/" + path)]
        }

        // A server share (`//server/share/...`) is mounted under /Volumes.
        let absolute = path.hasPrefix("//") ? "/Volumes" + path.dropFirst(1) : path
        var candidates = [standardized(absolute)]
        if absolute.hasPrefix("/Volumes/") {
            // The same volume when it is the startup disk.
            candidates.append(standardized(String(absolute.dropFirst("/Volumes".count))))
        } else if !absolute.hasPrefix("/Users/") {
            candidates.append(standardized("/Volumes" + absolute))
        }
        return candidates
    }

    /// The folders and file name of an entry, whatever style it was written in: no drive
    /// letter, no `.` or `..`. Used to find an entry written on another machine by the end
    /// of its path.
    static func components(of location: String) -> [String] {
        var path = cleaned(location)
        if isWindowsDrivePath(path) {
            path = String(path.dropFirst(2))
        }
        return path.split(separator: "/").map(String.init).filter { $0 != "." && $0 != ".." }
    }

    /// Whether the entry is an address to play from the network, not a file.
    static func isStream(_ location: String) -> Bool {
        guard let scheme = scheme(of: location) else { return false }
        return !fileSchemes.contains(scheme)
    }

    /// `file` as seen from `directory`, with `/` separators, or nil when they are on
    /// different volumes and no relative path can join them.
    static func relative(from directory: String, to file: String) -> String? {
        let from = pathComponents(directory)
        let to = pathComponents(file)
        guard volume(of: from).map(comparable) == volume(of: to).map(comparable) else { return nil }

        var shared = 0
        while shared < from.count, shared < to.count - 1, comparable(from[shared]) == comparable(to[shared]) {
            shared += 1
        }

        let up = Array(repeating: "..", count: from.count - shared)
        return (up + to[shared...]).joined(separator: "/")
    }

    /// A path in the one form paths are compared in: precomposed Unicode, no trailing slash.
    static func normalized(_ path: String) -> String {
        let composed = path.precomposedStringWithCanonicalMapping
        return composed.count > 1 && composed.hasSuffix("/") ? String(composed.dropLast()) : composed
    }

    // MARK: - Private

    private static let fileSchemes: Set<String> = ["file", "smb", "afp", "nfs"]

    private static func scheme(of location: String) -> String? {
        guard let range = location.range(of: "^[A-Za-z][A-Za-z0-9+.-]*://", options: .regularExpression) else { return nil }
        return location[range].dropLast(3).lowercased()
    }

    /// The entry as a path with `/` separators: no scheme, and percent escapes decoded
    /// where it was written as a URL.
    private static func cleaned(_ location: String) -> String {
        var path = location.trimmingCharacters(in: .whitespaces)
        if let scheme = scheme(of: path), fileSchemes.contains(scheme) {
            path = String(path.dropFirst(scheme.count + "://".count))
            path = path.removingPercentEncoding ?? path
            // `file://host/path` and `smb://server/share` name a place under /Volumes.
            if !path.hasPrefix("/") { path = "//" + path }
        }
        path = path.replacingOccurrences(of: "\\", with: "/")
        while path.hasPrefix("./") {
            path = String(path.dropFirst(2))
        }
        return path
    }

    private static func isWindowsDrivePath(_ path: String) -> Bool {
        path.range(of: "^[A-Za-z]:/", options: .regularExpression) != nil
    }

    /// Resolves `.` and `..` by text alone.
    private static func standardized(_ path: String) -> String {
        var components: [Substring] = []
        for component in path.split(separator: "/") {
            switch component {
            case ".": continue
            case "..": _ = components.popLast()
            default: components.append(component)
            }
        }
        return "/" + components.joined(separator: "/")
    }

    private static func pathComponents(_ path: String) -> [String] {
        standardized(path).split(separator: "/").map(String.init)
    }

    /// The volume a path lives on: the name under /Volumes, or the startup disk.
    private static func volume(of components: [String]) -> String? {
        components.count > 1 && components[0] == "Volumes" ? components[1] : ""
    }

    private static func comparable(_ component: String) -> String {
        component.precomposedStringWithCanonicalMapping
    }

    /// Whether `inner` is `outer` or lies inside it.
    static func folder(_ outer: String, holds inner: String) -> Bool {
        (normalized(inner).lowercased() + "/").hasPrefix(normalized(outer).lowercased() + "/")
    }

    /// Whether one folder is the other or lies inside it.
    static func overlap(_ first: String, _ second: String) -> Bool {
        folder(first, holds: second) || folder(second, holds: first)
    }
}
