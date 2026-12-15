import Foundation

/// How a playlist's page lists its songs. Raw values are persisted per playlist.
enum PlaylistViewType: String, CaseIterable, Identifiable {
    case songs
    case groupedByAlbum
    case albums

    var id: Self { self }

    var displayName: String {
        switch self {
        case .songs: return String(localized: "Songs")
        case .groupedByAlbum: return String(localized: "Grouped by Album")
        case .albums: return String(localized: "Albums")
        }
    }

    var icon: String {
        switch self {
        case .songs: return "list.bullet"
        case .groupedByAlbum: return "list.bullet.below.rectangle"
        case .albums: return "square.grid.2x2"
        }
    }
}
