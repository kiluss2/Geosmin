import Foundation

/// What a Home entity grid shows while the toolbar search is active.
struct EntityGridSearch {
    var artists: [ArtistEntity] = []
    var albums: [AlbumEntity] = []
    var categories: [CategoryEntity] = []
    /// Per entity id, why a card is listed when nothing printed on it matches.
    var captions: [UUID: String] = [:]

    /// Narrows `entities` to those the query reaches, by their own text or through one of
    /// `matchedTracks`, which are the library search results for the same query.
    static func narrow<T: Entity>(
        _ entities: [T],
        of filterType: LibraryFilterType,
        to query: String,
        matchedTracks: [Track]
    ) -> (entities: [T], captions: [UUID: String]) {
        let tracksByKey = EntitySearch.group(
            matchedTracks,
            keys: { filterType.searchKeys(for: $0) },
            texts: \.searchTexts
        )

        var hits: [UUID: [[String]]] = [:]
        var cards: [EntitySearch.Card<UUID>] = []
        var entitiesByID: [UUID: T] = [:]

        for entity in entities {
            let album = entity as? AlbumEntity
            let key = filterType.searchKey(forEntityNamed: entity.name, albumId: album?.albumId)

            hits[entity.id] = tracksByKey[key]
            cards.append(EntitySearch.Card(
                key: entity.id,
                visibleTexts: [entity.displayName, album?.artistName ?? "", album?.year ?? ""]
            ))
            entitiesByID[entity.id] = entity
        }

        var narrowed: [T] = []
        var captions: [UUID: String] = [:]

        for match in EntitySearch.arrange(cards, hits: hits, query: query) {
            guard let entity = entitiesByID[match.key] else { continue }
            narrowed.append(entity)
            captions[match.key] = match.caption
        }

        return (narrowed, captions)
    }
}
