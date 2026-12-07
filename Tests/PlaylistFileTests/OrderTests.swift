import Foundation

func runOrderTests() {
    typealias Removed = PlaylistOrder.Removed

    expect("a track removed from the middle returns to its place",
           PlaylistOrder.restoring([Removed(trackID: 2, index: 1)], into: [1, 3, 4]), [1, 2, 3, 4])
    expect("a track removed from the top returns to the top",
           PlaylistOrder.restoring([Removed(trackID: 1, index: 0)], into: [2, 3]), [1, 2, 3])
    expect("a track removed from the end returns to the end",
           PlaylistOrder.restoring([Removed(trackID: 4, index: 3)], into: [1, 2, 3]), [1, 2, 3, 4])
    expect("several removed tracks, neighbours among them, return to the order they had",
           PlaylistOrder.restoring(
               [Removed(trackID: 2, index: 1), Removed(trackID: 3, index: 2), Removed(trackID: 6, index: 5)],
               into: [1, 4, 5, 7]),
           [1, 2, 3, 4, 5, 6, 7])
    expect("the removed tracks may be given in any order",
           PlaylistOrder.restoring(
               [Removed(trackID: 6, index: 5), Removed(trackID: 2, index: 1), Removed(trackID: 3, index: 2)],
               into: [1, 4, 5, 7]),
           [1, 2, 3, 4, 5, 6, 7])
    expect("a track whose place is past the end of a playlist that shrank goes last",
           PlaylistOrder.restoring([Removed(trackID: 9, index: 8)], into: [1, 2]), [1, 2, 9])
    expect("a track that is in the playlist again is not put back twice",
           PlaylistOrder.restoring([Removed(trackID: 2, index: 0), Removed(trackID: 5, index: 1)], into: [1, 2, 3]), [1, 5, 2, 3])
    expect("the only track of a playlist returns to an empty playlist",
           PlaylistOrder.restoring([Removed(trackID: 1, index: 0)], into: []), [1])

    expect("the places of tracks about to be removed are their positions in the playlist",
           PlaylistOrder.places(of: [30, 10], in: [10, 20, 30]), [Removed(trackID: 10, index: 0), Removed(trackID: 30, index: 2)])
    expect("a track that is not in the playlist has no place",
           PlaylistOrder.places(of: [99], in: [10, 20]), [])
}
