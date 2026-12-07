import Foundation

/// Narrows a grid of entity cards (albums, artists, genres...) to a search query.
///
/// The library search decides which tracks match; this decides which cards those tracks
/// bring in, in what order, and what a card says when nothing printed on it matches.
/// Foundation only: `Tests/run.sh` compiles this file on its own.
enum EntitySearch {
    /// Shorter queries are not searched, matching `LibrarySearch`.
    static let minimumQueryLength = 2

    /// A card as the grid prints it.
    struct Card<Key: Hashable> {
        let key: Key
        /// Everything the card shows (name, artist, year), so a match there needs no caption.
        let visibleTexts: [String]
    }

    struct Match<Key: Hashable>: Equatable {
        let key: Key
        /// Why the card is here when its own text doesn't say: the matching track title or
        /// field, then "+N" for further ones.
        let caption: String?
    }

    static func isActive(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).count >= minimumQueryLength
    }

    /// Whether every word of `query` starts some word of `texts`, ignoring case and accents.
    /// Mirrors the prefix matching of the FTS index closely enough to rank and caption cards;
    /// the index alone decides which tracks match.
    static func matches(_ query: String, in texts: [String]) -> Bool {
        let queryWords = words(in: query)
        guard !queryWords.isEmpty else { return false }

        let textWords = texts.flatMap(words(in:))
        return queryWords.allSatisfy { queryWord in
            textWords.contains { $0.hasPrefix(queryWord) }
        }
    }

    /// Keeps the cards the query reaches: first those matching by their own text, then those
    /// brought in only by a matched track, each group in the order the cards came in.
    /// - Parameter hits: per card, its matched tracks, each as its searchable texts with the
    ///   title first.
    static func arrange<Key: Hashable>(_ cards: [Card<Key>], hits: [Key: [[String]]], query: String) -> [Match<Key>] {
        guard isActive(query) else {
            return cards.map { Match(key: $0.key, caption: nil) }
        }

        var matchingByOwnText: [Match<Key>] = []
        var matchingByTrack: [Match<Key>] = []

        for card in cards {
            if matches(query, in: card.visibleTexts) {
                matchingByOwnText.append(Match(key: card.key, caption: nil))
            } else if let tracks = hits[card.key], !tracks.isEmpty {
                matchingByTrack.append(Match(key: card.key, caption: caption(for: tracks, query: query)))
            }
        }

        return matchingByOwnText + matchingByTrack
    }

    /// Lists each item's texts under every card key it belongs to, keeping the items' order.
    static func group<Item, Key: Hashable>(
        _ items: [Item],
        keys: (Item) -> [Key],
        texts: (Item) -> [String]
    ) -> [Key: [[String]]] {
        var grouped: [Key: [[String]]] = [:]
        for item in items {
            let itemTexts = texts(item)
            for key in keys(item) {
                grouped[key, default: []].append(itemTexts)
            }
        }
        return grouped
    }

    // MARK: - Private

    /// The text of each track that explains the match: its first field matching the whole
    /// query, else its title when the query matched across several fields.
    private static func caption(for tracks: [[String]], query: String) -> String? {
        var reasons: [String] = []
        for texts in tracks {
            let reason = texts.first { matches(query, in: [$0]) } ?? texts.first
            if let reason, !reason.isEmpty, !reasons.contains(reason) {
                reasons.append(reason)
            }
        }

        guard let first = reasons.first else { return nil }
        return reasons.count > 1 ? "\(first) +\(reasons.count - 1)" : first
    }

    private static func words(in text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }
}
