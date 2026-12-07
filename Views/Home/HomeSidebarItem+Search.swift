import Foundation

extension HomeSidebarItem {
    /// Whether this Home page narrows itself to the toolbar search. The other pages hand the
    /// search to the Library tab, which lists the matching tracks.
    func searchesInPlace(playlists: [Playlist]) -> Bool {
        switch source {
        case .fixed(let type):
            return type == .tracks
        case .pinned(let pinnedItem):
            switch pinnedItem.itemType {
            case .category:
                return true
            case .playlist:
                // A station collection lists radio stations, which the search doesn't cover.
                guard let playlist = playlists.first(where: { $0.id == pinnedItem.playlistId }) else { return false }
                return playlist.type != .stations
            case .library, .folder:
                return false
            }
        }
    }
}
