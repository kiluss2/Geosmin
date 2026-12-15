import SwiftUI

/// The track table of a playlist's page.
struct PlaylistTrackList: View {
    let playlist: Playlist
    let tracks: [Track]
    let playbackTargetID: UUID
    let grouping: TrackGrouping
    @Binding var sortOrder: [KeyPathComparator<Track>]

    @EnvironmentObject private var playlistManager: PlaylistManager

    var body: some View {
        TrackView(
            tracks: tracks,
            playlistID: playlist.id,
            entityID: nil,
            playbackTargetID: playbackTargetID,
            grouping: grouping,
            sortOrder: $sortOrder,
            onPlayTrack: { track in
                if let index = playlist.tracks.firstIndex(of: track) {
                    playlistManager.playTrackFromPlaylist(playlist, at: index)
                }
            },
            contextMenuItems: { track, _ in
                TrackContextMenu.createMenuItems(
                    for: track,
                    playlistManager: playlistManager,
                    currentContext: .playlist(playlist)
                )
            }
        )
    }
}
