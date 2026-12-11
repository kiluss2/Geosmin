//
// DTSWave
//
// Surround rips are often DTS streams wrapped in a WAVE header that claims plain
// 16-bit stereo PCM, so they could be burned to a CD. Read at face value they are
// loud hiss. Crescendo picks its decoder by file extension: `.wav` goes to Core
// Audio, which believes the header, while FFmpeg (which the `.dts` extension goes to)
// looks inside and finds the DTS. So such a file is handed over under a `.dts` name.
//

import CryptoKit
import Foundation

enum DTSWave {
    static let fileExtensions: Set<String> = ["wav", "wave"]

    /// The codec a scan records for such a file.
    static let codec = "dts"

    /// Enough for three of the largest DTS frames (16 KB) after some leading silence.
    static let headLength = 128 * 1024

    /// One way to pack a DTS stream into 16-bit samples, and how its frames then start.
    private struct Packing {
        let sync: [UInt8]
        /// How many of each sample's 16 bits carry the stream.
        let bits: Int
        let isLittleEndian: Bool
    }

    private static let packings = [
        Packing(sync: [0xFF, 0x1F, 0x00, 0xE8], bits: 14, isLittleEndian: true),
        Packing(sync: [0x1F, 0xFF, 0xE8, 0x00], bits: 14, isLittleEndian: false),
        Packing(sync: [0xFE, 0x7F, 0x01, 0x80], bits: 16, isLittleEndian: true),
        Packing(sync: [0x7F, 0xFE, 0x80, 0x01], bits: 16, isLittleEndian: false)
    ]

    /// The first `headLength` bytes of a wave file, or nil for another type of file or
    /// one that can't be read.
    static func head(of url: URL) -> Data? {
        guard fileExtensions.contains(url.pathExtension.lowercased()),
              let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: headLength)
    }

    /// Whether `head`, the first `headLength` bytes of a file, opens a WAVE file that
    /// carries DTS.
    static func isDTS(_ head: Data) -> Bool {
        firstFrame(in: [UInt8](head)) != nil
    }

    /// How many channels the DTS in `head` has, low-frequency one included, or nil when
    /// there is no DTS or its layout isn't a standard one.
    static func channelCount(_ head: Data) -> Int? {
        let bytes = [UInt8](head)
        guard let (packing, start) = firstFrame(in: bytes) else { return nil }

        func field(at position: Int, width: Int) -> Int {
            (position..<position + width).reduce(0) { value, bit in
                let sample = start + bit / packing.bits * 2
                let high = Int(bytes[packing.isLittleEndian ? sample + 1 : sample])
                let low = Int(bytes[packing.isLittleEndian ? sample : sample + 1])
                return value << 1 | (high << 8 | low) >> (packing.bits - 1 - bit % packing.bits) & 1
            }
        }

        // Main channels by the AMODE field: mono, the four kinds of stereo, 3/0, and so on.
        let mainChannels = [1, 2, 2, 2, 2, 3, 3, 4, 4, 5, 6, 6, 6, 7, 8, 8]
        let layout = field(at: 60, width: 6)
        guard mainChannels.indices.contains(layout) else { return nil }

        let hasLowFrequency = [1, 2].contains(field(at: 85, width: 2))
        // Extension kind 0 is DTS-ES: a back center on top of the main channels.
        let hasBackCenter = field(at: 83, width: 1) == 1 && field(at: 80, width: 3) == 0
        return mainChannels[layout] + (hasLowFrequency ? 1 : 0) + (hasBackCenter ? 1 : 0)
    }

    private static func firstFrame(in bytes: [UInt8]) -> (packing: Packing, start: Int)? {
        guard let audio = stereo16BitAudio(in: bytes) else { return nil }
        for packing in packings {
            if let start = firstFrame(startingWith: packing.sync, in: bytes[audio]) { return (packing, start) }
        }
        return nil
    }

    /// The range of the sample data, or nil unless `bytes` is 16-bit stereo PCM WAVE.
    private static func stereo16BitAudio(in bytes: [UInt8]) -> Range<Int>? {
        func littleEndian(at offset: Int, count: Int) -> Int {
            (0..<count).reduce(0) { $0 | Int(bytes[offset + $1]) << ($1 * 8) }
        }
        func matches(_ id: String, at offset: Int) -> Bool {
            bytes[offset..<offset + 4].elementsEqual(id.utf8)
        }

        guard bytes.count >= 12, matches("RIFF", at: 0), matches("WAVE", at: 8) else { return nil }

        var isPCM = false
        var offset = 12
        while offset + 8 <= bytes.count {
            let size = littleEndian(at: offset + 4, count: 4)
            let body = offset + 8
            if matches("fmt ", at: offset), body + 16 <= bytes.count {
                // 0xFFFE is the extensible header, which can also describe plain PCM.
                isPCM = [1, 0xFFFE].contains(littleEndian(at: body, count: 2))
                    && littleEndian(at: body + 2, count: 2) == 2
                    && littleEndian(at: body + 14, count: 2) == 16
            } else if matches("data", at: offset) {
                return isPCM ? body..<min(body + size, bytes.count) : nil
            }
            offset = body + size + size % 2
        }
        return nil
    }

    /// Four bytes can turn up in music by chance, so this wants three sync words in a
    /// row at one distance, and that distance to be a whole DTS frame: 32 samples per
    /// block at 4 bytes each, 6 to 128 blocks.
    private static func firstFrame(startingWith sync: [UInt8], in audio: ArraySlice<UInt8>) -> Int? {
        var previous: Int?
        var previousGap: Int?
        guard audio.count >= sync.count else { return nil }

        for offset in audio.startIndex...(audio.endIndex - sync.count)
        where audio[offset] == sync[0] && audio[offset..<offset + sync.count].elementsEqual(sync) {
            if let last = previous {
                let gap = offset - last
                if gap == previousGap, gap.isMultiple(of: 128), (768...16_384).contains(gap) { return last - gap }
                previousGap = gap
            }
            previous = offset
        }
        return nil
    }
}

/// Gives DTS WAVE files a `.dts` name the engine can be handed, as symbolic links, so
/// the files themselves are neither renamed nor copied.
final class DTSWaveAliases {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    /// The URL to play a file through, given the codec its scan found: an alias for a
    /// DTS WAVE file, else `url` itself.
    func playbackURL(for url: URL, codec: String?) -> URL {
        guard codec == DTSWave.codec, DTSWave.fileExtensions.contains(url.pathExtension.lowercased()) else { return url }
        return alias(for: url) ?? url
    }

    private func alias(for url: URL) -> URL? {
        let name = SHA256.hash(data: Data(url.path.utf8)).map { String(format: "%02x", $0) }.joined()
        let alias = directory.appendingPathComponent(name).appendingPathExtension("dts")
        let files = FileManager.default
        if (try? files.destinationOfSymbolicLink(atPath: alias.path)) == url.path { return alias }

        do {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            try files.createSymbolicLink(at: alias, withDestinationURL: url)
            return alias
        } catch {
            return nil
        }
    }
}
