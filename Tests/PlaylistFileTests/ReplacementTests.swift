import Foundation

private let lists = "/Volumes/D/Music/Lists"
private let header = "#EXTM3U\r\n"
private let rain = "/Volumes/D/Music/Album A/02 Rain.flac"
private let intro = "/Volumes/D/Music/Album A/01 Intro.flac"

private func replaced(_ replacements: [String: Int64], in file: String) -> String? {
    PlaylistFileReplacement.apply(
        replacements.compactMapValues { sampleLibrary.track(id: $0) },
        to: Data(file.utf8), fileExtension: "m3u8", playlistDirectory: lists
    ).map { String(decoding: $0, as: UTF8.self) }
}

func runReplacementTests() {
    let dawn = "#EXTINF:300,Artist - Dawn\r\n../Renamed/04 - Dawn.flac\r\n"

    expect("a copy is written in the place of the file it replaces",
           replaced([rain: 6], in: "../Album A/01 Intro.flac\n#EXTALB:A\n#EXTINF:200,x\n../Album A/02 Rain.flac\n../Loose/Sunny Day.mp3\n"),
           header + "../Album A/01 Intro.flac\r\n#EXTALB:A\r\n" + dawn + "../Loose/Sunny Day.mp3\r\n")
    expect("an absolute path and another letter case name the same file",
           replaced([rain: 6], in: "/Volumes/D/music/ALBUM A/02 rain.flac\n"), header + dawn)
    expect("a file of the same name elsewhere is left alone", replaced([intro: 6], in: "../Album B/01 Intro.flac\n"), nil)
    expect("lines that point at nothing, and streams, stay as written",
           replaced([rain: 6], in: "../Moved/01 Intro.flac\nhttps://example.com/live.mp3\n../Album A/02 Rain.flac\n"),
           header + "../Moved/01 Intro.flac\r\nhttps://example.com/live.mp3\r\n" + dawn)
    expect("a copy that already has a line keeps it",
           replaced([intro: 6], in: "../Album A/01 Intro.flac\n../Loose/Sunny Day.mp3\n../Renamed/04 - Dawn.flac\n"),
           header + "../Loose/Sunny Day.mp3\r\n../Renamed/04 - Dawn.flac\r\n")
    expect("two files with the same copy leave it the first place",
           replaced([intro: 6, rain: 6], in: "../Album A/02 Rain.flac\n../Loose/Sunny Day.mp3\n../Album A/01 Intro.flac\n"),
           header + dawn + "../Loose/Sunny Day.mp3\r\n")
}
