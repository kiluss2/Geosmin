import Foundation

extension [Track] {
    /// The tracks with the favorites changed since they were loaded, by track id.
    func applying(favoriteChanges: [Int64: Bool]) -> [Track] {
        guard !favoriteChanges.isEmpty else { return self }
        return map { track in
            guard let trackId = track.trackId, let isFavorite = favoriteChanges[trackId] else { return track }
            var changed = track
            changed.isFavorite = isFavorite
            return changed
        }
    }
}
