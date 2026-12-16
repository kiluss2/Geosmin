import SwiftUI

/// A playlist as a grid of its albums. Opening one lists the tracks of it that are in the
/// playlist, with a way back to the grid.
struct PlaylistAlbumsView: View {
    let playlist: Playlist
    let tracks: [Track]
    /// Compared by SwiftUI in place of `tracks`, which are equal by identity alone: without it a
    /// changed favorite would not reach this view.
    let favoriteChanges: [Int64: Bool]
    let playbackTargetID: UUID
    @Binding var sortOrder: [KeyPathComparator<Track>]
    /// The album listed in place of the grid. The page holds it: its sort menu differs for the two.
    @Binding var openAlbum: PlaylistAlbumKey?

    @ObservedObject private var sortManager = PlaylistSortManager.shared

    var body: some View {
        // Empty once the album's last track leaves the playlist: the grid shows again.
        let openTracks = openAlbum.map { key in tracks.filter { PlaylistAlbumKey($0) == key } } ?? []
        let showsGrid = openTracks.isEmpty

        // The grid stays in place under an opened album, so going back finds it where it was.
        ZStack {
            PlaylistAlbumGridView(
                playlist: playlist,
                tracks: tracks,
                favoriteChanges: favoriteChanges,
                playbackTargetID: playbackTargetID,
                sortField: sortField,
                sortOrder: sortOrder
            ) { openAlbum = $0 }
                .opacity(showsGrid ? 1 : 0)
                .allowsHitTesting(showsGrid)
                .disabled(!showsGrid)
                .accessibilityHidden(!showsGrid)

            if !showsGrid {
                VStack(alignment: .leading, spacing: 0) {
                    Button("Albums", systemImage: Icons.chevronLeft, action: closeAlbum)
                        .buttonStyle(.borderless)
                        .help("Back")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)

                    PlaylistTrackList(
                        playlist: playlist,
                        tracks: openTracks,
                        playbackTargetID: playbackTargetID,
                        grouping: .playlistAlbum,
                        sortOrder: $sortOrder
                    )
                }
            }
        }
        .onChange(of: showsGrid, initial: true) {
            if showsGrid { closeAlbum() }
        }
        .onChange(of: storedComparator) { _, newValue in
            applyStoredSort(newValue)
        }
    }

    private func closeAlbum() {
        openAlbum = nil
    }

    private var sortField: TrackSortField {
        sortManager.getSortField(for: playlist.id) == .custom ? .custom : TrackSortField.detect(from: sortOrder)
    }

    /// The sort chosen for this playlist; nil when it keeps the default or its own order.
    private var storedComparator: KeyPathComparator<Track>? {
        guard sortManager.hasSortPreference(for: playlist.id) else { return nil }
        let field = sortManager.getSortField(for: playlist.id)
        guard field != .custom else { return nil }
        return field.getComparator(ascending: sortManager.getSortAscending(for: playlist.id))
    }

    /// The sort menu leaves it to the track table to apply a choice, and the grid has no table.
    private func applyStoredSort(_ comparator: KeyPathComparator<Track>?) {
        guard openAlbum == nil, let comparator else { return }
        sortOrder = [comparator]
    }
}
