import Foundation

/// A sort choice, announced to every list that shares it. A playlist's choice concerns only the
/// lists of that playlist; without a playlist it is the library-wide sort.
enum TrackSortChange {
    private static let playlistIDKey = "playlistID"

    static func post(_ userInfo: [String: Any], for playlistID: UUID?) {
        var userInfo = userInfo
        userInfo[playlistIDKey] = playlistID
        NotificationCenter.default.post(name: .trackTableSortChanged, object: nil, userInfo: userInfo)
    }

    /// Lists stay alive in hidden tabs, so a list checks this before it applies or saves a change.
    static func isMeant(_ notification: Notification, for playlistID: UUID?) -> Bool {
        notification.userInfo?[playlistIDKey] as? UUID == playlistID
    }
}
