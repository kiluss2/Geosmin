import Foundation

// Logic tests for `Core/Playback/DTSWave.swift`.

// MARK: - Fixtures

private func chunk(_ id: String, _ body: [UInt8]) -> [UInt8] {
    let size = UInt32(body.count)
    let padding: [UInt8] = body.count.isMultiple(of: 2) ? [] : [0]
    return Array(id.utf8) + (0..<4).map { UInt8(truncatingIfNeeded: size >> ($0 * 8)) } + body + padding
}

private func format(tag: UInt16 = 1, channels: UInt8 = 2, bits: UInt8 = 16) -> [UInt8] {
    let blockAlign = channels * bits / 8
    return [UInt8(truncatingIfNeeded: tag), UInt8(tag >> 8), channels, 0, 0x44, 0xAC, 0, 0, 0x10, 0xB1, 2, 0, blockAlign, 0, bits, 0]
}

private func wave(_ chunks: [UInt8]..., form: String = "WAVE") -> Data {
    let body = Array(form.utf8) + chunks.flatMap { $0 }
    return Data(chunk("RIFF", body))
}

private func frames(_ sync: [UInt8], size: Int = 4096, count: Int = 4) -> [UInt8] {
    (0..<count).flatMap { _ in sync + [UInt8](repeating: 0x55, count: size - sync.count) }
}

private let sync14LE: [UInt8] = [0xFF, 0x1F, 0x00, 0xE8, 0xF1, 0x07]
private let sync14BE: [UInt8] = [0x1F, 0xFF, 0xE8, 0x00, 0x07, 0xF1]
private let sync16LE: [UInt8] = [0xFE, 0x7F, 0x01, 0x80]
private let sync16BE: [UInt8] = [0x7F, 0xFE, 0x80, 0x01]
private let fmt = chunk("fmt ", format())

// MARK: - Recognizing DTS

for (name, sync) in [("14-bit little-endian", sync14LE), ("14-bit big-endian", sync14BE),
                     ("16-bit little-endian", sync16LE), ("16-bit big-endian", sync16BE)] {
    expect("\(name) DTS is recognized", DTSWave.isDTS(wave(fmt, chunk("data", frames(sync)))), true)
}
expect(
    "DTS after leading silence is recognized",
    DTSWave.isDTS(wave(fmt, chunk("data", [UInt8](repeating: 0, count: 10_000) + frames(sync14LE)))),
    true
)
expect(
    "an odd-sized chunk before the audio is stepped over",
    DTSWave.isDTS(wave(fmt, chunk("LIST", [1, 2, 3]), chunk("data", frames(sync14LE)))),
    true
)
expect(
    "512-sample frames are recognized",
    DTSWave.isDTS(wave(fmt, chunk("data", frames(sync14LE, size: 2048)))),
    true
)
expect(
    "a data chunk cut short by the read is still recognized",
    DTSWave.isDTS(wave(fmt, chunk("data", frames(sync14LE, count: 40))).prefix(30_000)),
    true
)

// MARK: - Leaving ordinary audio alone

expect("silence is not DTS", DTSWave.isDTS(wave(fmt, chunk("data", [UInt8](repeating: 0, count: 60_000)))), false)
expect(
    "music that happens to hold one sync word is not DTS",
    DTSWave.isDTS(wave(fmt, chunk("data", frames(sync14LE, count: 1) + [UInt8](repeating: 0x33, count: 60_000)))),
    false
)
expect(
    "sync words at uneven distances are not DTS",
    DTSWave.isDTS(wave(fmt, chunk("data", frames(sync16LE, size: 1024, count: 1) + frames(sync16LE, size: 2048, count: 1)
        + frames(sync16LE, size: 4096, count: 1) + frames(sync16LE, size: 8192, count: 1)))),
    false
)
expect(
    "evenly spaced sync words that are no DTS frame length are not DTS",
    DTSWave.isDTS(wave(fmt, chunk("data", frames(sync16LE, size: 4100)))),
    false
)
expect(
    "24-bit audio is not DTS",
    DTSWave.isDTS(wave(chunk("fmt ", format(bits: 24)), chunk("data", frames(sync14LE)))),
    false
)
expect(
    "mono audio is not DTS",
    DTSWave.isDTS(wave(chunk("fmt ", format(channels: 1)), chunk("data", frames(sync14LE)))),
    false
)
expect(
    "compressed WAVE audio is not DTS-in-PCM",
    DTSWave.isDTS(wave(chunk("fmt ", format(tag: 0x55)), chunk("data", frames(sync14LE)))),
    false
)
expect(
    "sync words outside the audio do not count",
    DTSWave.isDTS(wave(fmt, chunk("LIST", frames(sync14LE)), chunk("data", [UInt8](repeating: 0, count: 60_000)))),
    false
)
expect("another RIFF kind is not DTS", DTSWave.isDTS(wave(fmt, chunk("data", frames(sync14LE)), form: "AVI ")), false)
expect("an empty file is not DTS", DTSWave.isDTS(Data()), false)
expect("a truncated header is not DTS", DTSWave.isDTS(wave(fmt).prefix(20)), false)

// MARK: - Channels

private enum Packing: CaseIterable { case words14LE, words14BE, words16LE, words16BE }

/// The start of a DTS frame, packed the way `packing` stores it.
private func frameHeader(
    layout: Int, lowFrequency: Int, extended: Int = 0, extensionKind: Int = 0, packing: Packing
) -> [UInt8] {
    let fields = [
        (0x7FFE8001, 32), (1, 1), (31, 5), (0, 1), (31, 7), (3583, 14), (layout, 6), (8, 4), (22, 5),
        (0, 5), (extensionKind, 3), (extended, 1), (0, 1), (lowFrequency, 2), (0, 9)
    ]
    let bits = fields.flatMap { value, width in (0..<width).map { value >> (width - 1 - $0) & 1 } }
    let width = [.words14LE, .words14BE].contains(packing) ? 14 : 16
    return stride(from: 0, to: bits.count - width + 1, by: width).flatMap { start -> [UInt8] in
        var word = bits[start..<start + width].reduce(0) { $0 << 1 | $1 }
        if width == 14, word & 0x2000 != 0 { word |= 0xC000 }
        let high = UInt8(word >> 8), low = UInt8(word & 0xFF)
        return [.words14LE, .words16LE].contains(packing) ? [low, high] : [high, low]
    }
}

private func surround(_ header: [UInt8]) -> Data { wave(fmt, chunk("data", frames(header))) }

// The first bytes of a real 6.1 rip.
private let ripHeader: [UInt8] = [
    0xFF, 0x1F, 0x00, 0xE8, 0xF1, 0x07, 0xDF, 0xFC, 0x98, 0xFC, 0x01, 0xEC, 0xE9, 0xF4, 0x09, 0x00, 0x7B, 0xEF
]
expect("a real 6.1 rip has seven channels", DTSWave.channelCount(surround(ripHeader)), 7)
for packing in Packing.allCases {
    expect(
        "5.1 is counted in \(packing)",
        DTSWave.channelCount(surround(frameHeader(layout: 9, lowFrequency: 2, packing: packing))),
        6
    )
}
expect(
    "stereo without a low-frequency channel is two",
    DTSWave.channelCount(surround(frameHeader(layout: 2, lowFrequency: 0, packing: .words16LE))),
    2
)
expect(
    "an extension that adds no channel is not counted",
    DTSWave.channelCount(surround(frameHeader(
        layout: 9, lowFrequency: 1, extended: 1, extensionKind: 2, packing: .words14LE
    ))),
    6
)
expect(
    "a layout the standard leaves open has no known count",
    DTSWave.channelCount(surround(frameHeader(layout: 40, lowFrequency: 1, packing: .words14LE))),
    nil
)
expect("ordinary audio has no DTS channel count", DTSWave.channelCount(wave(fmt, chunk("data", [0, 0, 0, 0]))), nil)

// MARK: - What the engine is handed

private let files = FileManager.default
private let root = files.temporaryDirectory.appendingPathComponent("DTSWaveTests-\(UUID().uuidString)")
try files.createDirectory(at: root, withIntermediateDirectories: true)

private func write(_ name: String, _ data: Data) throws -> URL {
    let url = root.appendingPathComponent(name)
    try data.write(to: url)
    return url
}

private let dtsData = wave(fmt, chunk("data", frames(sync14LE)))
private let aliasFolder = root.appendingPathComponent("aliases")
private let aliases = DTSWaveAliases(directory: aliasFolder)
private let dts = try write("19. 我只在乎你.wav", dtsData)
private let shouted = try write("LOUD.WAV", dtsData)
private let pcm = try write("plain.wav", wave(fmt, chunk("data", [UInt8](repeating: 0, count: 60_000))))
private let other = try write("song.flac", dtsData)

private let alias = aliases.playbackURL(for: dts, codec: "dts")
expect("a DTS wave file is handed over with a .dts name", alias.pathExtension, "dts")
expect("the alias leads to the original's bytes", try Data(contentsOf: alias), dtsData)
expect("the alias takes no copy of the file", try? files.destinationOfSymbolicLink(atPath: alias.path), dts.path)
expect("asking again gives the same alias", aliases.playbackURL(for: dts, codec: "dts"), alias)
expect("another DTS file gets its own alias", aliases.playbackURL(for: shouted, codec: "dts") == alias, false)
expect("the extension's case does not matter", aliases.playbackURL(for: shouted, codec: "dts").pathExtension, "dts")
expect("a wave file scanned as plain audio is handed over as it is", aliases.playbackURL(for: pcm, codec: "wav"), pcm)
expect("a file with no known codec is handed over as it is", aliases.playbackURL(for: pcm, codec: nil), pcm)
expect("what the scan found decides, without opening the file", aliases.playbackURL(for: dts, codec: "wav"), dts)
expect("a DTS file of another type is handed over as it is", aliases.playbackURL(for: other, codec: "dts"), other)

try? files.removeItem(at: aliasFolder)
expect(
    "an alias that was cleared away is made again",
    try Data(contentsOf: aliases.playbackURL(for: dts, codec: "dts")),
    dtsData
)

private let blocked = try write("blocked", Data())
expect(
    "a file plays under its own name when no alias can be made",
    DTSWaveAliases(directory: blocked).playbackURL(for: dts, codec: "dts"),
    dts
)

// MARK: - Reading the start of a file

expect("a wave file's start is read", DTSWave.head(of: dts), dtsData)
expect("other file types are not read", DTSWave.head(of: other), nil)
expect("an unreadable file has no start", DTSWave.head(of: root.appendingPathComponent("gone.wav")), nil)

try files.removeItem(at: root)
finish()
