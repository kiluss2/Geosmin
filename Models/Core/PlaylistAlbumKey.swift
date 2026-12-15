import Foundation

/// Which album a playlist track belongs to. Tracks without an album record go by name, the
/// same identity `AlbumEntity` gives them.
enum PlaylistAlbumKey: Hashable {
    case database(Int64)
    case name(String)

    init(_ track: Track) {
        if let albumId = track.albumId {
            self = .database(albumId)
        } else {
            self = .name(track.album.lowercased())
        }
    }
}
