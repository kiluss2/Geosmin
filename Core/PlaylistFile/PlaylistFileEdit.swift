import Foundation

/// A change the user made to a playlist in the app, as library track ids. It is applied to
/// the file as it is on disk, never written from the app's own copy of the playlist.
enum PlaylistFileEdit: Equatable {
    /// Appended in order; tracks already in the file are skipped.
    case add([Int64])
    case remove(Set<Int64>)
    /// The named tracks first, in this order; tracks it does not name keep their order
    /// after them.
    case reorder([Int64])
    /// The playlist becomes exactly these tracks, in this order.
    case replaceAll([Int64])
    /// Put a track at a position among the playlist's tracks (Undo of a removal).
    case insert(Int64, at: Int)
}
