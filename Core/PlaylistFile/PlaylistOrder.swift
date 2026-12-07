import Foundation

/// Where tracks sat in a playlist, so that tracks removed from it can return to their places.
enum PlaylistOrder {
    /// A track taken out of a playlist and the position it had there.
    struct Removed: Equatable {
        let trackID: Int64
        let index: Int
    }

    /// The places of `trackIDs` in a playlist whose tracks are `order`, top to bottom.
    /// A track that is not in the playlist has none.
    static func places(of trackIDs: Set<Int64>, in order: [Int64]) -> [Removed] {
        order.enumerated().compactMap { index, trackID in
            trackIDs.contains(trackID) ? Removed(trackID: trackID, index: index) : nil
        }
    }

    /// `current` with the removed tracks back at the positions they had. A track that is in
    /// the playlist again stays where it is; a position past the end means last.
    static func restoring(_ removed: [Removed], into current: [Int64]) -> [Int64] {
        var order = current
        var present = Set(current)
        for entry in removed.sorted(by: { $0.index < $1.index }) where present.insert(entry.trackID).inserted {
            order.insert(entry.trackID, at: min(max(entry.index, 0), order.count))
        }
        return order
    }
}
