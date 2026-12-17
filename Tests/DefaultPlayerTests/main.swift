import Foundation
import UniformTypeIdentifiers

/// Stands in for macOS: answers each request as told and notes the order.
@MainActor
final class FakeSystem {
    enum Answer { case use, keep, keepSilently, fail }

    let thisApp = URL(filePath: "/Applications/This.app")
    let otherCopy = URL(filePath: "/Users/me/Build/This.app")
    let otherApp = URL(filePath: "/Applications/Other.app")
    var apps: [UTType: URL] = [:]
    var answers: [UTType: Answer] = [:]
    var asked: [String] = []
    var openRequests = 0
    var mostOpenRequests = 0
    var onRequest: (UTType) async -> Void = { _ in }

    func manager(for extensions: [String]) -> DefaultPlayerManager {
        let types = OpenableFileType.types(forExtensions: extensions)
        for type in types where apps[type.contentType] == nil { apps[type.contentType] = otherApp }
        return DefaultPlayerManager(
            types: types,
            handlers: FileTypeHandlers(
                defaultApp: { type in MainActor.assumeIsolated { self.apps[type] } },
                copiesOfThisApp: { [self.thisApp, self.otherCopy] },
                makeThisAppDefault: { type in try await self.request(type) }
            )
        )
    }

    private func request(_ type: UTType) async throws {
        asked.append(type.identifier)
        openRequests += 1
        mostOpenRequests = max(mostOpenRequests, openRequests)
        defer { openRequests -= 1 }
        await onRequest(type)
        await Task.yield()
        switch answers[type] ?? .use {
        case .use: apps[type] = thisApp
        case .keep:
            // What macOS 27 returns for the dialog's Keep button.
            throw CocoaError(
                .fileReadUnknown,
                userInfo: [NSUnderlyingErrorKey: NSError(domain: NSOSStatusErrorDomain, code: -128)]
            )
        case .keepSilently: break
        case .fail: throw CocoaError(.fileReadUnknown)
        }
    }
}

func extensions(_ types: [OpenableFileType]) -> [[String]] {
    types.map(\.fileExtensions).sorted { $0.joined() < $1.joined() }
}

func type(_ fileExtension: String) -> OpenableFileType {
    OpenableFileType.types(forExtensions: [fileExtension])[0]
}

// MARK: - The list of types

expect(
    "extensions of one type share a row",
    extensions(OpenableFileType.types(forExtensions: ["mp3", "aif", "aiff", "m3u", "m3u8"])),
    [["aif", "aiff"], ["m3u", "m3u8"], ["mp3"]]
)
expect(
    "no row for a type that is unknown, or not audio",
    extensions(OpenableFileType.types(forExtensions: ["mp3", "notarealext", "mp4", "txt"])),
    [["mp3"]]
)

// MARK: - Asking

let mp3 = type("mp3"), wav = type("wav"), aiff = type("aiff")

do {
    let system = FakeSystem()
    system.apps[mp3.contentType] = system.thisApp
    let manager = system.manager(for: ["mp3", "wav", "aiff"])
    expect("a type this app opens is the default", manager.isDefault(for: mp3), true)
    manager.setSelected(true, mp3)
    expect("a type this app opens can't be selected", manager.selection, [])
    manager.selectAll()
    expect("Select All leaves it out", manager.selection, [wav.id, aiff.id])
    manager.setSelected(false, aiff)
    await manager.makeDefaultForSelection()
    expect("only selected types are asked for", system.asked, [wav.id])
    expect("an accepted type is the default", manager.isDefault(for: wav), true)
    expect("others keep their app", manager.defaultApps[aiff.id], system.otherApp)
    expect("nothing stays selected", manager.selection, [])
    expect("the run ended", manager.isAsking, false)
}

do {
    let system = FakeSystem()
    system.answers = [mp3.contentType: .keep, wav.contentType: .fail]
    let manager = system.manager(for: ["mp3", "wav", "aiff"])
    manager.selectAll()
    await manager.makeDefaultForSelection()
    expect("a refusal or an error doesn't end the run", Set(system.asked), [mp3.id, wav.id, aiff.id])
    expect("one request at a time", system.mostOpenRequests, 1)
    expect("a declined type keeps its app", manager.defaultApps[mp3.id], system.otherApp)
    expect("a failed type keeps its app", manager.defaultApps[wav.id], system.otherApp)
    expect("the accepted type changed", manager.isDefault(for: aiff), true)
    expect("only the error is reported", manager.failedTypes, [wav])
}

do {
    let system = FakeSystem()
    system.answers = [mp3.contentType: .keepSilently]
    let manager = system.manager(for: ["mp3"])
    manager.selectAll()
    await manager.makeDefaultForSelection()
    expect("success without a change isn't believed", manager.isDefault(for: mp3), false)
}

do {
    let system = FakeSystem()
    let manager = system.manager(for: ["mp3", "wav", "aiff"])
    manager.selectAll()
    system.onRequest = { _ in
        manager.stopAsking()
        manager.setSelected(false, aiff)
        await manager.makeDefaultForSelection()
    }
    await manager.makeDefaultForSelection()
    expect("stopping skips the rest, and a second run can't start", system.asked.count, 1)
    expect("the skipped types stay selected", manager.selection.count, 2)
    system.onRequest = { _ in }
    await manager.makeDefaultForSelection()
    expect("the next run asks for them", system.asked.count, 3)
}

do {
    let system = FakeSystem()
    let manager = system.manager(for: ["mp3"])
    manager.selectAll()
    system.apps[mp3.contentType] = system.thisApp
    await manager.makeDefaultForSelection()
    expect("a type changed in Finder meanwhile isn't asked for", system.asked, [])
}

do {
    let system = FakeSystem()
    system.apps[mp3.contentType] = system.otherCopy
    expect("another copy of this app counts as this app", system.manager(for: ["mp3"]).isDefault(for: mp3), true)
}

finish()
