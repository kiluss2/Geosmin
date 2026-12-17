import Foundation
import UniformTypeIdentifiers

/// A file type macOS lets an app be the default for. Several extensions can share one
/// (`.ogg`, `.oga` and `.opus` are all Ogg audio), so they can only change together.
struct OpenableFileType: Identifiable, Hashable {
    let contentType: UTType

    /// Lowercased, without a leading dot.
    let fileExtensions: [String]

    var id: String { contentType.identifier }

    var name: String {
        contentType.localizedDescription ?? fileExtensions.map { $0.uppercased() }.joined(separator: ", ")
    }

    /// The types behind `fileExtensions` that the app declares in Info.plist: audio and M3U
    /// playlists. Extensions this Mac has no type for (often `.ape`, `.dsf`) are left out,
    /// since Finder doesn't offer the app for them either.
    static func types(forExtensions fileExtensions: [String]) -> [Self] {
        var extensionsByType: [UTType: Set<String>] = [:]
        for fileExtension in fileExtensions {
            guard let type = UTType(filenameExtension: fileExtension),
                  !type.isDynamic,
                  type.conforms(to: .audio) || type.conforms(to: .m3uPlaylist) else { continue }
            extensionsByType[type, default: []].insert(fileExtension.lowercased())
        }
        return extensionsByType
            .map { Self(contentType: $0.key, fileExtensions: $0.value.sorted()) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
