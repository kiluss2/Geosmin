import AppKit

/// Settings > General > Default Player: which app opens each file type, and the requests to
/// make it this one.
///
/// Shared, so requests still waiting for an answer survive closing Settings and a second run
/// can't start on top of them.
@MainActor
final class DefaultPlayerManager: ObservableObject {
    static let shared = DefaultPlayerManager(
        types: OpenableFileType.types(forExtensions: AudioFormat.supportedExtensions + ["m3u", "m3u8"])
    )

    let types: [OpenableFileType]

    /// The app that opens each type, by type id. Always what macOS reports.
    @Published private(set) var defaultApps: [String: URL] = [:]
    @Published private(set) var selection: Set<String> = []
    /// The type macOS is asking the user about.
    @Published private(set) var typeBeingAsked: OpenableFileType?
    /// No further types will be asked about, though the question on screen still counts.
    @Published private(set) var isStopping = false
    /// The types the last run could not change. One the user declined isn't among them.
    @Published private(set) var failedTypes: [OpenableFileType] = []

    private let handlers: FileTypeHandlers
    private var copiesOfThisApp: Set<URL> = []

    init(types: [OpenableFileType], handlers: FileTypeHandlers = .system) {
        self.types = types
        self.handlers = handlers
        refresh()
    }

    var isAsking: Bool { typeBeingAsked != nil }

    var selectableTypes: [OpenableFileType] { types.filter { !isDefault(for: $0) } }

    func isDefault(for type: OpenableFileType) -> Bool {
        guard let app = defaultApps[type.id] else { return false }
        return copiesOfThisApp.contains(app.standardizedFileURL)
    }

    func refresh() {
        copiesOfThisApp = Set(handlers.copiesOfThisApp().map(\.standardizedFileURL))
        var apps: [String: URL] = [:]
        for type in types {
            apps[type.id] = handlers.defaultApp(type.contentType)
        }
        if apps != defaultApps { defaultApps = apps }
        selection.formIntersection(selectableTypes.map(\.id))
    }

    func setSelected(_ isSelected: Bool, _ type: OpenableFileType) {
        guard !isAsking else { return }
        if isSelected, !isDefault(for: type) {
            selection.insert(type.id)
        } else {
            selection.remove(type.id)
        }
    }

    func selectAll() {
        guard !isAsking else { return }
        selection = Set(selectableTypes.map(\.id))
    }

    /// Asks for the selected types one after another: macOS shows a dialog for each, and they
    /// pile up when a request is made before the last one is answered.
    func makeDefaultForSelection() async {
        guard !isAsking else { return }
        refresh()
        isStopping = false
        failedTypes = []
        defer { typeBeingAsked = nil }

        for type in types where selection.contains(type.id) {
            if isStopping { break }
            typeBeingAsked = type
            do {
                try await handlers.makeThisAppDefault(type.contentType)
                Logger.info("Asked to open \(type.id) by default")
            } catch {
                Logger.warning("Not the default for \(type.id): \(error)")
                if !Self.isDeclined(error) { failedTypes.append(type) }
            }
            selection.remove(type.id)
            refresh()
        }
    }

    func stopAsking() {
        isStopping = true
    }

    /// Keeping the old app comes back as a file error ("The file couldn’t be opened") that has
    /// `userCanceledErr` underneath.
    private static func isDeclined(_ error: Error) -> Bool {
        let error = error as NSError
        return ([error] + error.underlyingErrors.map { $0 as NSError }).contains {
            $0.domain == NSOSStatusErrorDomain && $0.code == Int(userCanceledErr)
        }
    }
}
