import SwiftUI

/// Geosmin's accent as the orange-to-violet gradient of its app icon, for the highlights the
/// app draws itself (sidebar selection, the playing queue row, selected tabs, progress fill).
/// System controls only take one color and use the coral `AccentColor` asset, which sits in
/// the middle of this gradient. The orange end is deeper than the icon's so white text on it
/// stays readable.
enum AccentGradient {
    static let leading = Color(red: 0.882, green: 0.459, blue: 0.290)
    static let trailing = Color(red: 0.537, green: 0.341, blue: 0.722)

    static var horizontal: LinearGradient {
        LinearGradient(colors: [leading, trailing], startPoint: .leading, endPoint: .trailing)
    }
}
