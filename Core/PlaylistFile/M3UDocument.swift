import Foundation

/// An M3U playlist as its entries and the comment lines around them.
///
/// Every line keeps the bytes it was read with, so an entry the app does not rewrite goes
/// back to the file exactly as it came, whatever encoding it was in. Foundation only.
struct M3UDocument: Equatable {
    static let header = "#EXTM3U"
    static let infoPrefix = "#EXTINF:"

    struct Item: Equatable {
        fileprivate enum Kind { case comment, info, location }

        fileprivate struct Line: Equatable {
            let bytes: Data
            let kind: Kind
        }

        /// The entry as written: a path in any style, or an address.
        let location: String
        /// The `#EXTINF` line directly describing this entry, when it has one.
        let info: String?
        /// The entry's lines in file order: comments above it, then the location.
        fileprivate let lines: [Line]
        /// The location was not UTF-8, so `location` is a reading of its bytes that may
        /// not be the name the file really has.
        let hasUnknownEncoding: Bool

        /// Seconds from `#EXTINF`; zero and negative lengths, which players write for
        /// "unknown", count as none.
        var duration: Double? {
            guard let seconds = infoParts?.seconds, seconds > 0 else { return nil }
            return seconds
        }

        var title: String? {
            guard let title = infoParts?.title, !title.isEmpty else { return nil }
            return title
        }

        /// A new entry with no comment lines of its own.
        init(location: String, info: String?) {
            self.init(location: location, info: info, comments: [])
        }

        /// The entry that takes `old`'s place: its `#EXTINF` and location are new, the other
        /// comment lines above it stay.
        init(location: String, info: String?, replacing old: Item) {
            self.init(location: location, info: info, comments: old.lines.filter { $0.kind == .comment })
        }

        private init(location: String, info: String?, comments: [Line]) {
            self.location = location
            self.info = info
            self.hasUnknownEncoding = false
            var lines = comments
            if let info {
                lines.append(Line(bytes: Data(info.utf8), kind: .info))
            }
            lines.append(Line(bytes: Data(location.utf8), kind: .location))
            self.lines = lines
        }

        fileprivate init(location: String, info: String?, lines: [Line], hasUnknownEncoding: Bool) {
            self.location = location
            self.info = info
            self.lines = lines
            self.hasUnknownEncoding = hasUnknownEncoding
        }

        private var infoParts: (seconds: Double?, title: String)? {
            guard let info, info.uppercased().hasPrefix(M3UDocument.infoPrefix) else { return nil }
            let parts = info.dropFirst(M3UDocument.infoPrefix.count)
                .split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false)
            let seconds = parts.first.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            let title = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
            return (seconds, title)
        }
    }

    var items: [Item]
    /// Comment lines after the last entry.
    private var trailer: [Data] = []

    init(items: [Item] = []) {
        self.items = items
    }

    // MARK: - Reading

    static func parse(_ data: Data) -> M3UDocument {
        var document = M3UDocument()
        var pending: [Item.Line] = []
        var pendingInfo: String?

        for (index, rawLine) in lines(of: data).enumerated() {
            let bytes = trimmed(index == 0 ? withoutByteOrderMark(rawLine) : rawLine)
            guard !bytes.isEmpty else { continue }
            let text = decoded(bytes)

            if text.hasPrefix("#") {
                let upper = text.uppercased()
                if upper.hasPrefix(header) && document.items.isEmpty && pending.isEmpty {
                    continue
                }
                if upper.hasPrefix(infoPrefix) {
                    pendingInfo = text
                    pending.append(Item.Line(bytes: bytes, kind: .info))
                } else {
                    pending.append(Item.Line(bytes: bytes, kind: .comment))
                }
                continue
            }

            pending.append(Item.Line(bytes: bytes, kind: .location))
            let isUTF8 = String(data: bytes, encoding: .utf8) != nil
            document.items.append(Item(location: text, info: pendingInfo, lines: pending, hasUnknownEncoding: !isUTF8))
            pending = []
            pendingInfo = nil
        }

        document.trailer = pending.map(\.bytes)
        return document
    }

    // MARK: - Writing

    /// The file's bytes: the header, then every line ending in CRLF, which each of the
    /// user's players is known to read. A `.m3u` file starts with a byte order mark, without
    /// which Windows players read it in the legacy code page; a `.m3u8` file is UTF-8 by
    /// definition and gets none.
    func serialized(fileExtension: String) -> Data {
        let lineEnding = Data([0x0D, 0x0A])
        var data = Data()
        if fileExtension.lowercased() == "m3u" {
            data.append(contentsOf: Self.byteOrderMark)
        }
        data.append(Data(Self.header.utf8))
        data.append(lineEnding)

        for bytes in items.flatMap({ $0.lines.map(\.bytes) }) + trailer {
            data.append(bytes)
            data.append(lineEnding)
        }
        return data
    }

    // MARK: - Private

    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    /// The file's lines, whichever way they end: LF, CRLF, or the bare CR of old Mac files.
    private static func lines(of data: Data) -> [Data] {
        var lines: [Data] = []
        var line = Data()
        var previous: UInt8 = 0
        for byte in data {
            if byte == 0x0A, previous == 0x0D {
                // The second half of a CRLF, whose line the CR already ended.
            } else if byte == 0x0A || byte == 0x0D {
                lines.append(line)
                line = Data()
            } else {
                line.append(byte)
            }
            previous = byte
        }
        lines.append(line)
        return lines
    }

    private static func withoutByteOrderMark(_ line: Data) -> Data {
        line.starts(with: byteOrderMark) ? line.dropFirst(byteOrderMark.count) : line
    }

    /// Without the carriage return, spaces and tabs around a line.
    private static func trimmed(_ line: Data) -> Data {
        let blank: Set<UInt8> = [0x20, 0x09, 0x0D]
        guard let first = line.firstIndex(where: { !blank.contains($0) }),
              let last = line.lastIndex(where: { !blank.contains($0) }) else { return Data() }
        return Data(line[first...last])
    }

    /// UTF-8 when the line is valid UTF-8, else Latin-1, which maps every byte.
    private static func decoded(_ bytes: Data) -> String {
        String(data: bytes, encoding: .utf8) ?? String(String.UnicodeScalarView(bytes.map { Unicode.Scalar($0) }))
    }
}
