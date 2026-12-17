import SwiftUI

/// An artist's page as a grid of albums. A card counts, plays and opens only the artist's own
/// tracks on that album.
struct ArtistAlbumsView<TrackList: View>: View {
    let entityID: UUID
    let tracks: [Track]
    /// Compared by SwiftUI in place of `tracks`, which are equal by identity alone: without it a
    /// changed favorite would not reach this view.
    let favoriteChanges: [Int64: Bool]
    /// Orders an album whose tracks have no track numbers.
    let fallbackSortOrder: [KeyPathComparator<Track>]
    /// The album listed in place of the grid. The page holds it: its sort menu differs for the two.
    @Binding var openAlbum: AlbumGroupID?
    @ViewBuilder let trackList: ([Track]) -> TrackList

    var body: some View {
        // Empty once the album's last track leaves the library: the grid shows again.
        let openTracks = openAlbum.map { id in tracks.filter { ArtistTrackGrouper.albumGroupID(for: $0) == id } } ?? []

        let showsGrid = openTracks.isEmpty

        AlbumGridStack(showsGrid: showsGrid) {
            openAlbum = nil
        } grid: {
            ArtistAlbumGridView(
                entityID: entityID,
                tracks: tracks,
                favoriteChanges: favoriteChanges,
                fallbackSortOrder: fallbackSortOrder
            ) { openAlbum = $0 }
        } trackList: {
            trackList(openTracks)
        }
        .onChange(of: showsGrid, initial: true) {
            if showsGrid { openAlbum = nil }
        }
    }
}

private struct ArtistAlbumGridView: View {
    let entityID: UUID
    let tracks: [Track]
    let favoriteChanges: [Int64: Bool]
    let fallbackSortOrder: [KeyPathComparator<Track>]
    let onOpenAlbum: (AlbumGroupID) -> Void

    @EnvironmentObject private var playlistManager: PlaylistManager
    @EnvironmentObject private var libraryManager: LibraryManager
    /// False while an opened album covers the grid; the header's Play is then the album's.
    @Environment(\.isEnabled)
    private var isEnabled
    @State private var cards: [Card] = []

    @AppStorage("artistAlbumGroupsAscending")
    private var albumsAscending = true

    @AppStorage("artistAlbumGroupSortField")
    private var albumSortField: ArtistAlbumGroupSortField = .albumName

    private struct Card {
        let album: AlbumGroup
        let entity: AlbumEntity
    }

    private struct Content: Equatable {
        let tracks: [Track]
        let favoriteChanges: [Int64: Bool]
        let fallbackSortOrder: [KeyPathComparator<Track>]
        let albumSortField: ArtistAlbumGroupSortField
        let albumsAscending: Bool
    }

    var body: some View {
        EntityGridView(
            entities: cards.map(\.entity),
            quickPlayTracks: { card(for: $0)?.album.listedTracks ?? [] },
            onSelectEntity: { entity in
                if let card = card(for: entity) { onOpenAlbum(card.album.id) }
            },
            contextMenuItems: { libraryManager.contextMenuItems(for: $0) }
        )
        .task(id: content) {
            await loadCards()
        }
        .onReceive(NotificationCenter.default.publisher(for: .playEntityTracks), perform: playAll)
    }

    private var content: Content {
        Content(
            tracks: tracks,
            favoriteChanges: favoriteChanges,
            fallbackSortOrder: fallbackSortOrder,
            albumSortField: albumSortField,
            albumsAscending: albumsAscending
        )
    }

    private func loadCards() async {
        let content = content
        let loaded = await Task.detached(priority: .userInitiated) {
            ArtistTrackGrouper.groups(
                from: content.tracks.sorted(using: Track.artistSortOrder),
                usesDefaultOrdering: true,
                fallbackSortOrder: content.fallbackSortOrder,
                albumSortField: content.albumSortField,
                albumsAscending: content.albumsAscending,
                discsAscending: true
            )
            .map { Card(album: $0, entity: AlbumEntity(of: $0.listedTracks, key: String(describing: $0.id))) }
        }.value
        guard !Task.isCancelled else { return }
        cards = loaded
    }

    private func card(for entity: AlbumEntity) -> Card? {
        cards.first { $0.entity.id == entity.id }
    }

    /// The header's Play and Shuffle: album after album, as the grid shows them.
    private func playAll(_ notification: Notification) {
        guard isEnabled, notification.userInfo?["entityId"] as? String == entityID.uuidString else { return }
        let isShuffled = notification.userInfo?["shuffle"] as? Bool ?? false
        EntityQuickPlay.perform(
            isShuffled ? .shuffle : .play,
            tracks: cards.flatMap(\.album.listedTracks),
            playlistManager: playlistManager
        )
    }
}
