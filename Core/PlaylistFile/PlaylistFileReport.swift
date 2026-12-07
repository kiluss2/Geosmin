import Foundation

/// What a sync found wrong with a playlist file and did about it. Entries are quoted as
/// they were written in the file.
struct PlaylistFileReport: Equatable {
    struct Relink: Equatable {
        let from: String
        let to: String
    }

    /// Entries whose file had moved or been renamed, now pointing at it again.
    var relinked: [Relink] = []
    /// Entries with no file and nothing like it in the library: removed, or, while
    /// `needsConfirmation`, waiting for the user's word.
    var removed: [String] = []
    /// Entries the app could not be sure about, left in the file as written.
    var held: [String] = []
    /// Later entries for a track the playlist already had: removed.
    var duplicates: [String] = []
    /// Tracks on another volume than the playlist file, written with an absolute path that
    /// other machines will not find.
    var notPortable: [String] = []
    /// So many entries are gone that the library, not the playlist, may be what is wrong.
    /// Nothing was removed.
    var needsConfirmation = false

    var isEmpty: Bool {
        relinked.isEmpty && removed.isEmpty && held.isEmpty && duplicates.isEmpty && notPortable.isEmpty
    }
}
