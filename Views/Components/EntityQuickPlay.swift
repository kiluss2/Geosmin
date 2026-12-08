import SwiftUI

/// Plays an album, artist or category from its card in a Home grid, without opening it.
/// The tracks are read only when an action runs, so building a context menu stays cheap.
enum EntityQuickPlay {
    enum Action {
        case play
        case shuffle
        case playNext
        case addToQueue
    }

    @MainActor
    static func perform(_ action: Action, tracks: [Track], playlistManager: PlaylistManager) {
        guard !tracks.isEmpty else { return }

        switch action {
        case .play, .shuffle:
            start(tracks, shuffled: action == .shuffle, playlistManager: playlistManager)
        case .playNext:
            // An empty queue would start the first inserted track, which here is the last one.
            guard !playlistManager.currentQueue.isEmpty else {
                start(tracks, shuffled: false, playlistManager: playlistManager)
                return
            }
            for track in tracks.reversed() {
                playlistManager.playNext(track)
            }
        case .addToQueue:
            for track in tracks {
                playlistManager.addToQueue(track)
            }
        }
    }

    /// Play, Shuffle, Play Next and Add to Queue, followed by a divider.
    @MainActor
    static func menuItems(
        tracks: @escaping () -> [Track],
        playlistManager: PlaylistManager
    ) -> [ContextMenuItem] {
        func item(_ title: String, _ icon: String, _ action: Action) -> ContextMenuItem {
            .button(title: title, icon: icon) {
                perform(action, tracks: tracks(), playlistManager: playlistManager)
            }
        }
        return [
            item(String(localized: "Play"), Icons.playFill, .play),
            item(String(localized: "Shuffle"), Icons.shuffleFill, .shuffle),
            item(String(localized: "Play Next"), "text.line.first.and.arrowtriangle.forward", .playNext),
            item(String(localized: "Add to Queue"), "text.append", .addToQueue),
            .divider
        ]
    }

    /// Same as the detail page: Shuffle turns shuffle on, Play turns it off.
    @MainActor
    private static func start(_ tracks: [Track], shuffled: Bool, playlistManager: PlaylistManager) {
        playlistManager.isShuffleEnabled = shuffled
        let ordered = shuffled ? tracks.shuffled() : tracks
        guard let first = ordered.first else { return }
        playlistManager.playTrack(first, fromTracks: ordered)
        playlistManager.currentQueueSource = .library
    }
}

extension Track {
    /// Album by album, then disc and track: how an artist or category plays from its card.
    static var albumGroupedSortOrder: [KeyPathComparator<Track>] {
        [
            KeyPathComparator(\Track.album, order: .forward),
            KeyPathComparator(\Track.normalizedDiscNumber, order: .forward),
            KeyPathComparator(\Track.sortableTrackNumber, order: .forward)
        ]
    }
}
