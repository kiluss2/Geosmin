import AppKit
import UniformTypeIdentifiers

/// How macOS is asked which app opens a file type, and to change it.
struct FileTypeHandlers {
    /// The app that opens the type now.
    var defaultApp: (UTType) -> URL?

    /// Every copy of this app macOS knows. It remembers a default app by its identifier, so it
    /// can name another copy, whose Info.plist the sandbox may not let this one read.
    var copiesOfThisApp: () -> [URL]

    /// Asks for this app to open the type. macOS puts the question to the user and this
    /// returns once they have answered.
    var makeThisAppDefault: @MainActor (UTType) async throws -> Void

    static let system = Self(
        defaultApp: { NSWorkspace.shared.urlForApplication(toOpen: $0) },
        copiesOfThisApp: {
            [Bundle.main.bundleURL]
                + NSWorkspace.shared.urlsForApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        },
        makeThisAppDefault: { type in
            try await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: type)
        }
    )
}
