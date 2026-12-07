import Foundation

private func data(_ text: String) -> Data { Data(text.utf8) }
private func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }
private let bom = Data([0xEF, 0xBB, 0xBF])

func runDocumentTests() {
    // MARK: Reading

    let plain = M3UDocument.parse(data("#EXTM3U\n/music/a.mp3\n/music/b.mp3\n"))
    expect("entries are read in order", plain.items.map(\.location), ["/music/a.mp3", "/music/b.mp3"])

    let crlf = M3UDocument.parse(data("#EXTM3U\r\n/music/a.mp3\r\n/music/b.mp3\r\n"))
    expect("CRLF line endings leave no carriage return in an entry", crlf.items.map(\.location), ["/music/a.mp3", "/music/b.mp3"])

    let withBOM = M3UDocument.parse(bom + data("/music/a.mp3\n"))
    expect("a byte order mark is not part of the first entry", withBOM.items.map(\.location), ["/music/a.mp3"])

    let headerless = M3UDocument.parse(data("\n/music/a.mp3\n\n  \n/music/b.mp3"))
    expect("a file with no header, blank lines and no final newline keeps every entry",
           headerless.items.map(\.location), ["/music/a.mp3", "/music/b.mp3"])

    let info = M3UDocument.parse(data("#EXTM3U\n#EXTINF:173,Artist - Song\n/music/a.mp3\n/music/b.mp3\n"))
    expect("#EXTINF gives the next entry its length", info.items[0].duration, 173)
    expect("#EXTINF gives the next entry its title", info.items[0].title, "Artist - Song")
    expect("#EXTINF does not carry over to the entry after", info.items[1].duration, nil)

    let latin1 = M3UDocument.parse(Data([0x2F, 0x6D, 0x2F, 0x63, 0x61, 0x66, 0xE9, 0x2E, 0x6D, 0x70, 0x33, 0x0A]))
    expect("a line that is not UTF-8 is read as Latin-1", latin1.items.map(\.location), ["/m/café.mp3"])

    let crOnly = M3UDocument.parse(data("#EXTM3U\r/music/a.mp3\r/music/b.mp3\r"))
    expect("a file whose lines end in a bare carriage return keeps every entry",
           crOnly.items.map(\.location), ["/music/a.mp3", "/music/b.mp3"])
    let mixedEnds = M3UDocument.parse(data("/music/a.mp3\r\n/music/b.mp3\r/music/c.mp3\n"))
    expect("mixed line ends are each one line end", mixedEnds.items.map(\.location), ["/music/a.mp3", "/music/b.mp3", "/music/c.mp3"])

    expect("an entry that is not UTF-8 is marked as written in an unknown encoding", latin1.items[0].hasUnknownEncoding, true)
    expect("a UTF-8 entry is not marked so", plain.items[0].hasUnknownEncoding, false)

    // MARK: Writing

    let written = plain.serialized(fileExtension: "m3u8")
    expect("a written file starts with the header and ends every line with CRLF",
           text(written), "#EXTM3U\r\n/music/a.mp3\r\n/music/b.mp3\r\n")
    expect("a .m3u8 file gets no byte order mark", written.prefix(3) == bom, false)
    expect("a .m3u file gets a byte order mark", plain.serialized(fileExtension: "M3U").prefix(3) == bom, true)
    expect("the byte order mark is followed by the header",
           text(plain.serialized(fileExtension: "m3u").dropFirst(3)).hasPrefix("#EXTM3U\r\n"), true)

    let commented = M3UDocument.parse(data("#EXTM3U\n#PLAYLIST:Mine\n#EXTALB:Album\n#EXTINF:5,T\n/music/a.mp3\n# closing note\n"))
    expect("comment lines survive a round trip in place",
           text(commented.serialized(fileExtension: "m3u8")),
           "#EXTM3U\r\n#PLAYLIST:Mine\r\n#EXTALB:Album\r\n#EXTINF:5,T\r\n/music/a.mp3\r\n# closing note\r\n")

    expect("an entry read as Latin-1 is written back with its original bytes",
           Array(latin1.serialized(fileExtension: "m3u8")),
           Array(data("#EXTM3U\r\n")) + [0x2F, 0x6D, 0x2F, 0x63, 0x61, 0x66, 0xE9, 0x2E, 0x6D, 0x70, 0x33, 0x0D, 0x0A])

    var replaced = info
    replaced.items[0] = M3UDocument.Item(location: "../Album/a.flac", info: "#EXTINF:200,New - Title", replacing: info.items[0])
    expect("a rewritten entry carries its new #EXTINF and path",
           text(replaced.serialized(fileExtension: "m3u8")),
           "#EXTM3U\r\n#EXTINF:200,New - Title\r\n../Album/a.flac\r\n/music/b.mp3\r\n")

    var keptComment = commented
    keptComment.items[0] = M3UDocument.Item(location: "a.flac", info: nil, replacing: commented.items[0])
    expect("a rewritten entry keeps the other comment lines above it",
           text(keptComment.serialized(fileExtension: "m3u8")),
           "#EXTM3U\r\n#PLAYLIST:Mine\r\n#EXTALB:Album\r\na.flac\r\n# closing note\r\n")

    expect("a document parsed from its own output is the same document",
           M3UDocument.parse(commented.serialized(fileExtension: "m3u")), commented)

    // MARK: Paths

    let lists = "/Volumes/D/Music/Lists"
    expect("an absolute path is tried as written", PlaylistPath.candidates(for: "/Volumes/D/Music/a.mp3", playlistDirectory: lists).first, "/Volumes/D/Music/a.mp3")
    expect("a relative path is taken from the playlist's folder",
           PlaylistPath.candidates(for: "../Album/a.flac", playlistDirectory: lists).first, "/Volumes/D/Music/Album/a.flac")
    expect("backslashes count as separators",
           PlaylistPath.candidates(for: "..\\Album\\a.flac", playlistDirectory: lists).first, "/Volumes/D/Music/Album/a.flac")
    expect("a leading ./ is ignored", PlaylistPath.candidates(for: "./a.mp3", playlistDirectory: lists).first, "/Volumes/D/Music/Lists/a.mp3")
    expect("a file URL is decoded",
           PlaylistPath.candidates(for: "file:///Volumes/X/a%20b.mp3", playlistDirectory: lists).first, "/Volumes/X/a b.mp3")
    expect("a Windows drive path is not taken from the playlist's folder",
           PlaylistPath.candidates(for: "C:\\Music\\a.mp3", playlistDirectory: lists).contains { $0.hasPrefix(lists) }, false)

    expect("path components ignore the style the path was written in",
           PlaylistPath.components(of: "C:\\Music\\Album\\a.mp3"), ["Music", "Album", "a.mp3"])
    expect("path components of a POSIX path", PlaylistPath.components(of: "/storage/emulated/0/Music/a.mp3"), ["storage", "emulated", "0", "Music", "a.mp3"])

    expect("a web address is a stream, not a file", PlaylistPath.isStream("https://example.com/live.mp3"), true)
    expect("a file URL is not a stream", PlaylistPath.isStream("file:///a.mp3"), false)
    expect("a Windows drive path is not a stream", PlaylistPath.isStream("C:\\a.mp3"), false)

    expect("a track in a sibling folder is written relative to the playlist's folder",
           PlaylistPath.relative(from: lists, to: "/Volumes/D/Music/Album/a.flac"), "../Album/a.flac")
    expect("a track below the playlist's folder needs no ..", PlaylistPath.relative(from: lists, to: "/Volumes/D/Music/Lists/Sub/a.flac"), "Sub/a.flac")
    expect("a track on another volume has no relative path", PlaylistPath.relative(from: "/Volumes/A/Lists", to: "/Volumes/B/Music/a.flac"), nil)
    expect("a track on the startup disk has no relative path from an external volume",
           PlaylistPath.relative(from: lists, to: "/Users/me/Music/a.flac"), nil)
    expect("two paths on the startup disk are relative to each other",
           PlaylistPath.relative(from: "/Users/me/Lists", to: "/Users/me/Music/a.flac"), "../Music/a.flac")
    expect("a folder inside another overlaps it", PlaylistPath.overlap("/Volumes/D/Lists", "/Volumes/D/Lists/Rock"), true)
    expect("a folder overlaps the folder it is inside", PlaylistPath.overlap("/Volumes/D/Lists/Rock/", "/volumes/d/lists"), true)
    expect("a folder overlaps itself", PlaylistPath.overlap("/Volumes/D/Lists", "/Volumes/D/Lists/"), true)
    expect("folders whose names merely start alike do not overlap", PlaylistPath.overlap("/Volumes/D/Lists", "/Volumes/D/Lists 2"), false)

    expect("a folder holds a folder inside it", PlaylistPath.folder("/Volumes/D/Music", holds: "/Volumes/D/Music/Albums/"), true)
    expect("a folder holds itself", PlaylistPath.folder("/Volumes/D/Music/", holds: "/volumes/d/music"), true)
    expect("a folder does not hold the folder it is inside", PlaylistPath.folder("/Volumes/D/Music/Lists", holds: "/Volumes/D/Music"), false)
    expect("a folder does not hold one whose name merely starts alike", PlaylistPath.folder("/Volumes/D/Music", holds: "/Volumes/D/Music 2"), false)

    expect("folder names are compared whatever Unicode form they are written in",
           PlaylistPath.relative(from: "/Volumes/D/Caf\u{65}\u{301}/Lists", to: "/Volumes/D/Caf\u{E9}/a.flac"), "../a.flac")
}
