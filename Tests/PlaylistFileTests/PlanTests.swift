import Foundation

private let lists = "/Volumes/D/Music/Lists"
private let bom = Data([0xEF, 0xBB, 0xBF])
private func data(_ text: String) -> Data { Data(text.utf8) }
private func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }

private func plan(
    _ file: String,
    ext: String = "m3u8",
    library: PlaylistLibraryIndex = sampleLibrary,
    edit: PlaylistFileEdit? = nil,
    confirmed: Bool = false
) -> PlaylistFilePlan {
    PlaylistFilePlan.make(
        file: data(file), fileExtension: ext, playlistDirectory: lists, library: library,
        libraryComplete: true, fileExists: { _ in false }, edit: edit, confirmedRemoval: confirmed
    )
}

private let rain = "#EXTINF:200,Artist - Rain\r\n../Album A/02 Rain.flac\r\n"
private let intro = "#EXTINF:60,Artist - Intro\r\n../Album A/01 Intro.flac\r\n"
private let sunny = "#EXTINF:180,Artist - Sunny Day\r\n../Loose/Sunny Day.mp3\r\n"
private let dawn = "#EXTINF:300,Artist - Dawn\r\n../Renamed/04 - Dawn.flac\r\n"

func runPlanTests() {
    // MARK: Repairing the three styles

    let mac = plan("#EXTM3U\n/Volumes/D/Music/Album A/01 Intro.flac\n/Volumes/D/Music/Loose/Sunny Day.mp3\n/Volumes/D/Music/Gone Album/09 Unheard Of.flac\n", ext: "m3u")
    expect("absolute paths become relative, with #EXTINF, CRLF and the header",
           text(mac.data.dropFirst(3)), "#EXTM3U\r\n" + intro + sunny)
    expect("a .m3u file is written with a byte order mark", mac.data.prefix(3) == bom, true)
    expect("the playlist is the resolved tracks in file order", mac.trackIDs, [1, 4])
    expect("a gone entry is reported as removed", mac.report.removed, ["/Volumes/D/Music/Gone Album/09 Unheard Of.flac"])

    let android = plan("/storage/emulated/0/Music/Album A/02 Rain.flac\r\n/storage/emulated/0/Music/Old Place/Sunny Day.mp3\r\n")
    expect("paths from another machine become relative", text(android.data), "#EXTM3U\r\n" + rain + sunny)
    expect("only the entry whose file moved is reported as relinked",
           android.report.relinked,
           [PlaylistFileReport.Relink(from: "/storage/emulated/0/Music/Old Place/Sunny Day.mp3", to: "../Loose/Sunny Day.mp3")])

    let windows = PlaylistFilePlan.make(
        file: bom + data("#EXTM3U\r\n#EXTINF:240,Artist - Night Walk\r\n..\\Renamed\\03 Night Walk.flac\r\n"),
        fileExtension: "m3u8", playlistDirectory: lists, library: sampleLibrary,
        libraryComplete: true, fileExists: { _ in false }, edit: nil, confirmedRemoval: false
    )
    expect("a renamed file is written under its new name",
           text(windows.data), "#EXTM3U\r\n#EXTINF:240,Artist - Night Walk\r\n../Renamed/03 - Night Walk.flac\r\n")

    let again = plan(text(android.data))
    expect("a repaired file is left byte for byte as it is", again.data, android.data)
    expect("a repaired file has nothing to report", again.report.isEmpty, true)

    let commented = plan("#EXTM3U\n#EXTALB:Album A\n#EXTINF:1,old\n/Volumes/D/Music/Album A/02 Rain.flac\n")
    expect("other comment lines above a rewritten entry stay",
           text(commented.data), "#EXTM3U\r\n#EXTALB:Album A\r\n" + rain)

    // MARK: Entries the app leaves alone

    let held = plan("../Album A/01 Intro.flac\nhttps://example.com/live.mp3\n../Album A/02 Rain.flac\n")
    expect("a held entry is written back as it was, in place",
           text(held.data), "#EXTM3U\r\n" + intro + "https://example.com/live.mp3\r\n" + rain)
    expect("a held entry is reported", held.report.held, ["https://example.com/live.mp3"])
    expect("a held entry is not a track of the playlist", held.trackIDs, [1, 2])

    let duplicate = plan("../Album A/02 Rain.flac\n/Volumes/D/Music/Album A/02 Rain.flac\n")
    expect("a duplicate entry is dropped", text(duplicate.data), "#EXTM3U\r\n" + rain)
    expect("a duplicate entry is reported", duplicate.report.duplicates, ["/Volumes/D/Music/Album A/02 Rain.flac"])

    let otherVolume = PlaylistLibraryIndex(tracks: [
        PlaylistLibraryTrack(id: 9, path: "/Volumes/E/Far/Song.mp3", title: "Song", artist: "", duration: 0, trackNumber: nil, discNumber: nil)
    ])
    let far = plan("/Volumes/E/Far/Song.mp3\n", library: otherVolume)
    expect("a track on another volume keeps an absolute path, an unknown length is -1 and a missing artist is left out",
           text(far.data), "#EXTM3U\r\n#EXTINF:-1,Song\r\n/Volumes/E/Far/Song.mp3\r\n")
    expect("a track on another volume is reported as not portable", far.report.notPortable, ["/Volumes/E/Far/Song.mp3"])

    // MARK: Edits made in the app

    let base = "../Album A/01 Intro.flac\n../Album A/02 Rain.flac\n../Loose/Sunny Day.mp3\n"
    expect("added tracks go to the end", plan(base, edit: .add([6])).trackIDs, [1, 2, 4, 6])
    expect("an added track is written to the file", text(plan(base, edit: .add([6])).data), "#EXTM3U\r\n" + intro + rain + sunny + dawn)
    expect("adding a track already in the file changes nothing", plan(base, edit: .add([2])).trackIDs, [1, 2, 4])
    expect("adding a track the library does not know changes nothing", plan(base, edit: .add([99])).trackIDs, [1, 2, 4])
    expect("removed tracks leave the file", text(plan(base, edit: .remove([2])).data), "#EXTM3U\r\n" + intro + sunny)
    expect("a new order is written", plan(base, edit: .reorder([4, 1, 2])).trackIDs, [4, 1, 2])
    expect("tracks a new order does not name keep their order at the end", plan(base, edit: .reorder([4])).trackIDs, [4, 1, 2])
    expect("a replaced list keeps, adds and drops as told", plan(base, edit: .replaceAll([6, 1])).trackIDs, [6, 1])
    expect("a track is put back at its old position", plan(base, edit: .insert(6, at: 1)).trackIDs, [1, 6, 2, 4])
    expect("a position past the end means the end", plan(base, edit: .insert(6, at: 99)).trackIDs, [1, 2, 4, 6])
    expect("an edit is not a repair to report", plan(text(plan(base).data), edit: .remove([2])).report.isEmpty, true)

    let anchored = "../Album A/01 Intro.flac\nhttps://example.com/live.mp3\n../Album A/02 Rain.flac\n"
    expect("a held entry follows the track above it through a reorder",
           text(plan(anchored, edit: .reorder([2, 1])).data), "#EXTM3U\r\n" + rain + intro + "https://example.com/live.mp3\r\n")
    expect("a held entry outlives the track above it",
           text(plan(anchored, edit: .remove([1])).data), "#EXTM3U\r\nhttps://example.com/live.mp3\r\n" + rain)
    expect("a held entry outlives a replaced list",
           text(plan(anchored, edit: .replaceAll([4])).data), "#EXTM3U\r\nhttps://example.com/live.mp3\r\n" + sunny)

    // MARK: Many entries gone at once

    func bigLibrary(_ count: Int) -> PlaylistLibraryIndex {
        PlaylistLibraryIndex(tracks: (1...count).map {
            PlaylistLibraryTrack(id: Int64($0), path: "/Volumes/D/Music/Big/Song \($0).mp3", title: "Song \($0)",
                                 artist: "A", duration: 100, trackNumber: nil, discNumber: nil)
        })
    }
    func bigFile(present: Int, gone: Int) -> String {
        ((1...present).map { "../Big/Song \($0).mp3" } + (1...gone).map { "../Vanished/Lost Piece \($0).mp3" }).joined(separator: "\n") + "\n"
    }

    let many = plan(bigFile(present: 14, gone: 6), library: bigLibrary(14))
    expect("more than a fifth of the entries gone, and more than five, asks first", many.report.needsConfirmation, true)
    expect("until confirmed, the gone entries stay in the file", text(many.data).contains("../Vanished/Lost Piece 6.mp3\r\n"), true)
    expect("what would be removed is listed", many.report.removed.count, 6)
    expect("the playlist is still the tracks that resolved", many.trackIDs.count, 14)

    let confirmed = plan(bigFile(present: 14, gone: 6), library: bigLibrary(14), confirmed: true)
    expect("once confirmed, the gone entries are removed", text(confirmed.data).contains("Vanished"), false)
    expect("a confirmed removal no longer asks", confirmed.report.needsConfirmation, false)

    let five = plan(bigFile(present: 15, gone: 5), library: bigLibrary(15))
    expect("five entries gone are removed without asking", five.report.needsConfirmation, false)
    expect("five entries gone leave the file", text(five.data).contains("Vanished"), false)

    let small = plan(bigFile(present: 34, gone: 6), library: bigLibrary(34))
    expect("six of forty gone is under a fifth and is removed without asking", small.report.needsConfirmation, false)
}
