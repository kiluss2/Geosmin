import Foundation

/// File system access for playlist folders: sandbox bookmarks, listing playlist files, and
/// answering whether a file a playlist points at exists.
final class PlaylistFolderAccess {
    static let playlistExtensions: Set<String> = ["m3u", "m3u8"]

    /// Top-level folders of a Mac's startup disk. An absolute path under anything else
    /// (`/storage`, `/sdcard`, `/mnt`) was written on another machine and names no place here.
    private static let localRoots: Set<String> = [
        "Applications", "Library", "Network", "System", "Users", "Volumes", "bin", "cores", "etc",
        "home", "net", "opt", "private", "sbin", "tmp", "usr", "var"
    ]

    private var accessedURLs: [Int64: URL] = [:]

    /// The folder's location, with sandbox access started and kept while it stays reachable.
    /// Nil when the bookmark no longer resolves or access is refused; a folder added outside
    /// the sandbox has no bookmark and is used by its path.
    /// - Parameter onRelocated: called with the new location and a fresh bookmark when the
    ///   bookmark was stale or the folder is no longer where it was recorded.
    func url(for folder: PlaylistFolder, onRelocated: (URL, Data) -> Void) -> URL? {
        guard let folderID = folder.id else { return nil }
        if let url = accessedURLs[folderID] {
            if Self.isReachable(url) { return url }
            // Gone from where it was, perhaps mounted again elsewhere: resolve it afresh.
            url.stopAccessingSecurityScopedResource()
            accessedURLs[folderID] = nil
        }

        guard let bookmarkData = folder.bookmarkData else { return folder.url }
        var isStale = false
        guard let resolved = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }

        let url = resolved.standardizedFileURL
        guard url.startAccessingSecurityScopedResource() else {
            Logger.warning("Access to playlist folder '\(folder.name)' was refused")
            return nil
        }
        accessedURLs[folderID] = url

        if isStale || url.path != folder.url.standardizedFileURL.path,
           let fresh = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil) {
            onRelocated(url, fresh)
        }
        return url
    }

    func stopAccess(to folder: PlaylistFolder) {
        guard let folderID = folder.id, let url = accessedURLs.removeValue(forKey: folderID) else { return }
        url.stopAccessingSecurityScopedResource()
    }

    static func isReachable(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// Playlist files under `folder`, as paths relative to it. Hidden files and the `._`
    /// companions macOS leaves on non-Mac volumes are not playlists.
    /// - Returns: nil when the folder could not be listed in full, as when its drive is
    ///   ejected meanwhile. A file missing from such a listing says nothing.
    static func playlistFiles(in folder: URL) -> [String]? {
        var failed = false
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in
                failed = true
                return true
            }
        ) else { return nil }

        let base = folder.standardizedFileURL.path
        var files: [String] = []
        for case let url as URL in enumerator {
            guard playlistExtensions.contains(url.pathExtension.lowercased()),
                  !url.lastPathComponent.hasPrefix("._"),
                  (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(base + "/") else { continue }
            files.append(String(path.dropFirst(base.count + 1)))
        }
        guard !failed, isReachable(folder) else { return nil }
        return files.sorted()
    }

    /// Whether this build runs in the App Sandbox, where a folder is only reachable again
    /// after a relaunch through its bookmark.
    static var isSandboxed: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    /// Answers, for the entry resolver, whether a file is at `path`: yes or no inside the
    /// folders the app may read, no for a path that names no place on a Mac, and nil
    /// (cannot tell) anywhere else.
    static func fileExistence(readableRoots: [String]) -> (String) -> Bool? {
        let roots = readableRoots.map { PlaylistPath.normalized($0) + "/" }
        return { path in
            let normalized = PlaylistPath.normalized(path)
            if roots.contains(where: { normalized.hasPrefix($0) }) {
                return FileManager.default.fileExists(atPath: path)
            }
            guard let top = normalized.split(separator: "/").first else { return false }
            return localRoots.contains(String(top)) ? nil : false
        }
    }
}
