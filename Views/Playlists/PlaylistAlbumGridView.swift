import SwiftUI

/// The albums of a playlist as cards. A card counts, plays and opens only the tracks the
/// playlist holds.
struct PlaylistAlbumGridView: View {
    let playlist: Playlist
    let tracks: [Track]
    /// Compared by SwiftUI in place of `tracks`, which are equal by identity alone: without it a
    /// changed favorite would not reach this view.
    let favoriteChanges: [Int64: Bool]
    let playbackTargetID: UUID
    let sortField: TrackSortField
    let sortOrder: [KeyPathComparator<Track>]
    let onOpenAlbum: (PlaylistAlbumKey) -> Void

    @EnvironmentObject private var playlistManager: PlaylistManager
    @EnvironmentObject private var libraryManager: LibraryManager
    /// False while an opened album covers the grid; the header's Play is then the album's.
    @Environment(\.isEnabled)
    private var isEnabled
    @State private var albums: [PlaylistAlbum] = []

    private struct Content: Equatable {
        let tracks: [Track]
        let favoriteChanges: [Int64: Bool]
        let sortField: TrackSortField
        let sortOrder: [KeyPathComparator<Track>]
    }

    var body: some View {
        EntityGridView(
            entities: albums.map(\.entity),
            quickPlayTracks: tracks(of:),
            onSelectEntity: open
        ) { libraryManager.contextMenuItems(for: $0) }
            .task(id: content) {
                await loadAlbums()
            }
            .onReceive(NotificationCenter.default.publisher(for: .playPlaylistTracks), perform: playAll)
    }

    private var content: Content {
        Content(tracks: tracks, favoriteChanges: favoriteChanges, sortField: sortField, sortOrder: sortOrder)
    }

    private func loadAlbums() async {
        let tracks = tracks
        let sortField = sortField
        let sortOrder = sortOrder
        let loaded = await Task.detached(priority: .userInitiated) {
            let listed = sortField == .custom ? tracks : tracks.sorted(using: sortOrder)
            return PlaylistAlbum.albums(in: listed, sortedBy: sortField)
        }.value
        guard !Task.isCancelled else { return }
        albums = loaded
    }

    private func album(for entity: AlbumEntity) -> PlaylistAlbum? {
        albums.first { $0.entity.id == entity.id }
    }

    private func tracks(of entity: AlbumEntity) -> [Track] {
        album(for: entity)?.tracks ?? []
    }

    private func open(_ entity: AlbumEntity) {
        guard let album = album(for: entity) else { return }
        onOpenAlbum(album.key)
    }

    /// The header's Play and Shuffle: album after album, as the grid shows them.
    private func playAll(_ notification: Notification) {
        guard isEnabled, notification.userInfo?["targetID"] as? UUID == playbackTargetID else { return }
        playlistManager.playTracks(
            albums.flatMap(\.tracks),
            of: playlist,
            shuffled: notification.userInfo?["shuffle"] as? Bool ?? false
        )
    }
}
