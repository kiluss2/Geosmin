import Foundation

/// How a playlist that mirrors a file is marked in the sidebar.
enum PlaylistFileMark {
    case none
    /// It mirrors a file in a playlist folder.
    case linked
    /// Its playlist folder cannot be reached, so it cannot be changed.
    case locked

    /// Replaces the playlist's own icon; nil keeps it.
    var icon: String? {
        switch self {
        case .none: nil
        case .linked: "doc.text"
        case .locked: "externaldrive.badge.xmark"
        }
    }
}
