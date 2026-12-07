import Foundation

private let lists = "/Volumes/D/Music/Lists"

private func track(_ id: Int64, _ path: String, _ title: String, _ duration: Double, number: Int? = nil) -> PlaylistLibraryTrack {
    PlaylistLibraryTrack(id: id, path: path, title: title, artist: "Artist", duration: duration, trackNumber: number, discNumber: nil)
}

let sampleLibrary = PlaylistLibraryIndex(tracks: [
    track(1, "/Volumes/D/Music/Album A/01 Intro.flac", "Intro", 60, number: 1),
    track(2, "/Volumes/D/Music/Album A/02 Rain.flac", "Rain", 200, number: 2),
    track(3, "/Volumes/D/Music/Album B/01 Intro.flac", "Intro", 90, number: 1),
    track(4, "/Volumes/D/Music/Loose/Sunny Day.mp3", "Sunny Day", 180),
    track(5, "/Volumes/D/Music/Renamed/03 - Night Walk.flac", "Night Walk", 240, number: 3),
    track(6, "/Volumes/D/Music/Renamed/04 - Dawn.flac", "Dawn", 300, number: 4),
    track(7, "/Volumes/D/Music/Renamed/05 - Dusk.flac", "Dusk", 210, number: 5)
])

private func resolve(
    _ locations: [String],
    info: [String?] = [],
    complete: Bool = true,
    exists: @escaping (String) -> Bool? = { _ in false }
) -> [PlaylistEntryState] {
    let items = locations.enumerated().map { index, location in
        M3UDocument.Item(location: location, info: index < info.count ? info[index] : nil)
    }
    return PlaylistEntryResolver.resolve(items, playlistDirectory: lists, library: sampleLibrary, libraryComplete: complete, fileExists: exists)
}

func runResolverTests() {
    // MARK: The entry already points at the track

    expect("an absolute path of a library track resolves to it",
           resolve(["/Volumes/D/Music/Album A/02 Rain.flac"]), [.resolved(trackID: 2, moved: false)])
    expect("a path relative to the playlist's folder resolves",
           resolve(["../Album A/02 Rain.flac"]), [.resolved(trackID: 2, moved: false)])
    expect("a Windows-style relative path resolves",
           resolve(["..\\Album A\\02 Rain.flac"]), [.resolved(trackID: 2, moved: false)])
    expect("a path differing only in letter case resolves",
           resolve(["/volumes/d/music/album a/02 rain.FLAC"]), [.resolved(trackID: 2, moved: false)])
    expect("an absolute path from another machine resolves by the end of its path",
           resolve(["/storage/emulated/0/Music/Album A/02 Rain.flac"]), [.resolved(trackID: 2, moved: false)])
    expect("the folder above the file name tells apart two files of the same name",
           resolve(["/storage/emulated/0/Album B/01 Intro.flac"]), [.resolved(trackID: 3, moved: false)])

    expect("among entries from another machine, the one whose folders differ from the rest has moved",
           resolve(["/storage/emulated/0/Music/Album A/02 Rain.flac", "/storage/emulated/0/Music/Album A/01 Intro.flac",
                    "/storage/emulated/0/Music/Elsewhere/Loose/Sunny Day.mp3"]),
           [.resolved(trackID: 2, moved: false), .resolved(trackID: 1, moved: false), .resolved(trackID: 4, moved: true)])
    expect("the end of a path is not enough when the entry's length contradicts the track's",
           resolve(["/storage/x/Album B/01 Intro.flac"], info: ["#EXTINF:300,Artist - Intro"]), [.held(.ambiguous)])

    // MARK: The file moved or was renamed

    expect("a file name found once in the library resolves to its new place",
           resolve(["/Volumes/D/Music/Old Place/Sunny Day.mp3"]), [.resolved(trackID: 4, moved: true)])
    expect("a file name found once is refused when the entry's length contradicts the track's",
           resolve(["/Volumes/D/Music/Old Place/Sunny Day.mp3"], info: ["#EXTINF:30,Artist - Sunny Day"]), [.held(.ambiguous)])
    expect("files renamed inside their folder resolve by track number and title",
           resolve(["/Volumes/D/Music/Renamed/03 Night Walk.flac", "/Volumes/D/Music/Renamed/04 Dawn.flac", "/Volumes/D/Music/Renamed/05 Dusk.flac"]),
           [.resolved(trackID: 5, moved: true), .resolved(trackID: 6, moved: true), .resolved(trackID: 7, moved: true)])

    // MARK: The app cannot be sure

    expect("a file name shared by two library tracks is held",
           resolve(["/storage/somewhere/01 Intro.flac"]), [.held(.ambiguous)])
    expect("an entry whose title another library track carries is held",
           resolve(["/Volumes/D/Music/Gone Album/07 Rain.flac"]), [.held(.ambiguous)])
    expect("a file that exists but is not in the library is held",
           resolve(["/Volumes/D/Other/Speech.wav"], exists: { _ in true }), [.held(.existsOutsideLibrary)])
    expect("a path the app cannot check is held",
           resolve(["/Users/someone/Music/Speech.wav"], exists: { _ in nil }), [.held(.cannotVerify)])
    expect("a stream address is held", resolve(["https://example.com/live.mp3"]), [.held(.notAFile)])
    expect("only the path as written can be uncheckable; a guessed variant of it that cannot be checked does not hold the entry",
           resolve(["/storage/emulated/0/Gone Album/09 Unheard Of.flac"], exists: { $0.hasPrefix("/Volumes/") ? nil : false }), [.gone])

    // MARK: The track is gone

    expect("an entry with no file and no look-alike is gone",
           resolve(["/Volumes/D/Music/Gone Album/09 Unheard Of.flac"]), [.gone])
    expect("nothing is gone while the library is incomplete",
           resolve(["/Volumes/D/Music/Gone Album/09 Unheard Of.flac"], complete: false), [.held(.libraryIncomplete)])
    expect("an incomplete library still resolves what it can",
           resolve(["../Album A/02 Rain.flac"], complete: false), [.resolved(trackID: 2, moved: false)])

    // MARK: Duplicates

    expect("a second entry for the same track is a duplicate",
           resolve(["../Album A/02 Rain.flac", "/Volumes/D/Music/Album A/02 Rain.flac"]),
           [.resolved(trackID: 2, moved: false), .duplicate])
    expect("the earlier entry keeps the place even when the later one has the exact path",
           resolve(["/Volumes/D/Music/Old Place/Sunny Day.mp3", "/Volumes/D/Music/Loose/Sunny Day.mp3"]),
           [.resolved(trackID: 4, moved: true), .duplicate])
    expect("a renamed file is not matched to a track another entry already points at",
           resolve(["/Volumes/D/Music/Renamed/03 - Night Walk.flac", "/Volumes/D/Music/Renamed/03 Night Walk.flac"]),
           [.resolved(trackID: 5, moved: false), .held(.ambiguous)])
    // MARK: Never a guess where the file can be seen, or its name cannot be read

    expect("a file that is where the entry says is not taken for a same-named track elsewhere",
           resolve(["/Volumes/D/Music/New Album/Sunny Day.mp3"], exists: { $0 == "/Volumes/D/Music/New Album/Sunny Day.mp3" }),
           [.held(.existsOutsideLibrary)])
    expect("a file that is where the entry says is not taken for a track whose path ends alike",
           resolve(["/Volumes/X/Album A/02 Rain.flac"], exists: { $0 == "/Volumes/X/Album A/02 Rain.flac" }),
           [.held(.existsOutsideLibrary)])
    expect("where the app may not look, a file name found once still resolves",
           resolve(["/Volumes/D/Music/Old Place/Sunny Day.mp3"], exists: { _ in nil }), [.resolved(trackID: 4, moved: true)])

    let legacy = M3UDocument.parse(Data("/Volumes/D/Music/Gone/caf".utf8) + Data([0xE9]) + Data(".mp3\n".utf8)).items
    expect("an entry in an unknown encoding is never gone: its real name could not be read",
           PlaylistEntryResolver.resolve(legacy, playlistDirectory: lists, library: sampleLibrary, libraryComplete: true) { _ in false },
           [.held(.unknownEncoding)])

    expect("a second entry found only by its name is kept while the library is incomplete",
           resolve(["/Volumes/D/Music/Loose/Sunny Day.mp3", "/Volumes/D/Music/Old Place/Sunny Day.mp3"], complete: false),
           [.resolved(trackID: 4, moved: false), .held(.libraryIncomplete)])
    expect("with the library whole, that second entry is a duplicate",
           resolve(["/Volumes/D/Music/Loose/Sunny Day.mp3", "/Volumes/D/Music/Old Place/Sunny Day.mp3"]),
           [.resolved(trackID: 4, moved: false), .duplicate])
}
