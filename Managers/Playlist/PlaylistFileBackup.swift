import Foundation

/// Keeps each playlist file as it was before the app first changed it.
///
/// The copies live in the app's own data folder, not beside the playlists, where other
/// players would list them as playlists too.
enum PlaylistFileBackup {
    static var directory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let bundleID = Bundle.main.bundleIdentifier ?? About.bundleIdentifier
        return appSupport
            .appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent("Playlist File Originals", isDirectory: true)
    }

    /// Saves `original` as the file's untouched copy unless one is already kept. The copy is
    /// never overwritten: it is the file from before the app's first write.
    /// - Returns: false when the copy could not be made, in which case the file must not be written.
    static func keepOriginal(_ original: Data, folder: PlaylistFolder, relativePath: String) -> Bool {
        let copy = directory
            .appendingPathComponent(folder.name + " (\(folder.id ?? 0))", isDirectory: true)
            .appendingPathComponent(relativePath)
        guard !FileManager.default.fileExists(atPath: copy.path) else { return true }

        do {
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try original.write(to: copy, options: .atomic)
            return true
        } catch {
            Logger.error("Could not keep the original of playlist file '\(relativePath)': \(error)")
            return false
        }
    }
}
