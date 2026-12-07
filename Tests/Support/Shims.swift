import Foundation

// Stand-ins for the two app declarations `M3UTrackMatcher.swift` leans on, so that file
// compiles into the logic tests without the rest of the app.

enum M3UFormat {
    static let header = "#EXTM3U"
    static let infoPrefix = "#EXTINF:"
    static let commentPrefix = "#"
    static let lineEnding = "\r\n"
}

extension String {
    var nilIfEmpty: String? { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self }
}
