import SwiftUI

/// A grid of albums, or the list of the one opened from it with a way back. The grid stays in
/// place under an opened album, so going back finds it where it was.
struct AlbumGridStack<Grid: View, TrackList: View>: View {
    let showsGrid: Bool
    let onBack: () -> Void
    @ViewBuilder let grid: Grid
    @ViewBuilder let trackList: TrackList

    var body: some View {
        ZStack {
            grid
                .opacity(showsGrid ? 1 : 0)
                .allowsHitTesting(showsGrid)
                .disabled(!showsGrid)
                .accessibilityHidden(!showsGrid)

            if !showsGrid {
                VStack(alignment: .leading, spacing: 0) {
                    Button("Albums", systemImage: Icons.chevronLeft, action: onBack)
                        .buttonStyle(.borderless)
                        .help("Back")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)

                    trackList
                }
            }
        }
    }
}
