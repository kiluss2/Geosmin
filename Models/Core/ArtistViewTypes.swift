import Foundation

/// How each artist's page lists its songs, by entity id, for the artists someone chose a view
/// for. Kept per artist because a grid of covers suits the few with many albums, and is only an
/// extra click for the rest. The raw value is what `@AppStorage` saves.
struct ArtistViewTypes: RawRepresentable, Equatable {
    private var types: [String: String]

    init() {
        types = [:]
    }

    init?(rawValue: String) {
        guard let types = try? JSONDecoder().decode([String: String].self, from: Data(rawValue.utf8)) else {
            return nil
        }
        self.types = types
    }

    var rawValue: String {
        (try? JSONEncoder().encode(types)).flatMap { String(bytes: $0, encoding: .utf8) } ?? "{}"
    }

    subscript(id: UUID) -> SongListViewType? {
        get { types[id.uuidString].flatMap(SongListViewType.init) }
        set { types[id.uuidString] = newValue?.rawValue }
    }
}
