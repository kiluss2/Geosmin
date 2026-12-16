//
// PlaylistFolderSync
//
// Keeps the playlists of the chosen playlist folders and their `.m3u` / `.m3u8` files the
// same thing. The file is the source of truth: a sync reads it, resolves and repairs its
// entries (`PlaylistFilePlan`), rewrites it when needed and sets the playlist in the app to
// the result. An edit made in the app is applied on top of the file as it is on disk, so a
// change made by another player is never overwritten with the app's older copy.
//

import AppKit
import Combine
import CryptoKit
import Foundation

final class PlaylistFolderSync: ObservableObject {
    /// A removal of so many entries that the user is asked first.
    struct PendingRemoval: Identifiable, Equatable {
        let playlistID: UUID
        let playlistName: String
        let entries: [String]
        var id: UUID { playlistID }
    }

    @Published private(set) var folders: [PlaylistFolder] = []
    /// The file each linked playlist mirrors.
    @Published private(set) var links: [UUID: PlaylistFileLink] = [:]
    /// Linked playlists whose folder cannot be reached right now. They are shown, but not
    /// editable: there is no file to write the edit to.
    @Published private(set) var lockedPlaylistIDs: Set<UUID> = []
    /// What the last sync found in each file that still needs the user's eye.
    @Published private(set) var reports: [UUID: PlaylistFileReport] = [:]
    @Published var pendingRemoval: PendingRemoval?

    /// A linked file not found this many syncs in a row was deleted outside the app. More
    /// than one, so a player saving by delete-and-recreate does not cost the playlist.
    private static let missingSyncsBeforeRemoval = 2
    private static let minimumActivationInterval: TimeInterval = 5

    private weak var playlistManager: PlaylistManager?
    private let access = PlaylistFolderAccess()
    private var tail: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var cachedLibrary: (revision: String, index: PlaylistLibraryIndex)?
    private var lastActivationSync = Date.distantPast
    /// Removals the user said no to, so the same question is not asked on every sync.
    private var declinedRemovals: [UUID: [String]] = [:]
    /// Playlists whose file was looked at since launch. The first look always reads the whole
    /// file, so what it still holds unresolved can be shown; later ones skip an unchanged file.
    private var examined: Set<UUID> = []

    private var libraryManager: LibraryManager? { playlistManager?.libraryManager }

    /// False while a scan or another library job is rewriting the library. Its end triggers
    /// the sync that was not run meanwhile.
    @MainActor private var isLibrarySettled: Bool {
        guard let libraryManager else { return false }
        return !libraryManager.isScanning && !NotificationManager.shared.isActivityInProgress
    }
    private var database: DatabaseManager? { libraryManager?.databaseManager }

    // MARK: - Lifecycle

    @MainActor
    func start(playlistManager: PlaylistManager) {
        guard self.playlistManager == nil else { return }
        self.playlistManager = playlistManager
        reloadLinks()

        // Views watch the playlist manager; what changes here changes what they show.
        objectWillChange
            .sink { [weak playlistManager] _ in playlistManager?.objectWillChange.send() }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                Task { @MainActor in self?.syncAfterActivation() }
            }
            .store(in: &cancellables)

        // A refresh scans the music folders side by side and each clears `isScanning` as it
        // ends, so the flag alone can read false mid-refresh. The activity indicator spans
        // the whole refresh; a sync waits for both, and runs when either one ends.
        playlistManager.libraryManager?.$isScanning
            .dropFirst()
            .removeDuplicates()
            .filter { !$0 }
            .sink { [weak self] _ in
                Task { @MainActor in await self?.syncAll(reason: "library scan finished") }
            }
            .store(in: &cancellables)

        NotificationManager.shared.$isActivityInProgress
            .dropFirst()
            .removeDuplicates()
            .filter { !$0 }
            .sink { [weak self] _ in
                Task { @MainActor in await self?.syncAll(reason: "library activity finished") }
            }
            .store(in: &cancellables)

        Task { @MainActor in await syncAll(reason: "launch") }
    }

    @MainActor
    private func syncAfterActivation() {
        guard Date().timeIntervalSince(lastActivationSync) > Self.minimumActivationInterval else { return }
        lastActivationSync = Date()
        Task { @MainActor in await syncAll(reason: "app became active") }
    }

    // MARK: - State

    func isLinked(_ playlistID: UUID) -> Bool {
        links[playlistID] != nil
    }

    func isLocked(_ playlistID: UUID) -> Bool {
        lockedPlaylistIDs.contains(playlistID)
    }

    /// The file a linked playlist mirrors, when its folder can be reached.
    @MainActor
    func fileURL(of playlistID: UUID) -> URL? {
        guard let link = links[playlistID],
              let folder = folders.first(where: { $0.id == link.folderID }),
              let folderURL = reachableURL(of: folder) else { return nil }
        return folderURL.appendingPathComponent(link.relativePath)
    }

    /// Name of the file a linked playlist mirrors.
    func fileName(of playlistID: UUID) -> String? {
        links[playlistID].map { URL(fileURLWithPath: $0.relativePath).lastPathComponent }
    }

    func playlistCount(in folder: PlaylistFolder) -> Int {
        links.values.filter { $0.folderID == folder.id }.count
    }

    @MainActor
    func isAvailable(_ folder: PlaylistFolder) -> Bool {
        reachableURL(of: folder) != nil
    }

    var backupDirectory: URL { PlaylistFileBackup.directory }

    /// Shows the folder holding each file as it was before the app first changed it.
    @MainActor
    func revealBackups() {
        try? FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([backupDirectory])
    }

    // MARK: - Folders

    /// Asks for folders to add, as the library does for music folders.
    @MainActor
    func presentAddFolderPanel() {
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = false
        openPanel.canChooseDirectories = true
        openPanel.allowsMultipleSelection = true
        openPanel.prompt = String(localized: "Add Playlist Folder")
        openPanel.message = String(localized: "Select folders containing your .m3u and .m3u8 playlist files")

        guard let window = NSApp.keyWindow else { return }
        openPanel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            let urls = openPanel.urls
            Task { @MainActor in
                for url in urls {
                    // The bookmark lets a sandboxed build reach the folder again after a relaunch.
                    let bookmark = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
                    guard bookmark != nil || !PlaylistFolderAccess.isSandboxed else {
                        Logger.error("Failed to create a bookmark for playlist folder \(url.path)")
                        NotificationManager.shared.addMessage(.error, String(localized: "Couldn't add the playlist folder “\(url.lastPathComponent)”"))
                        continue
                    }
                    await self?.addFolder(url, bookmarkData: bookmark)
                }
            }
        }
    }

    @MainActor
    func addFolder(_ url: URL, bookmarkData: Data?) async {
        guard let database else { return }
        let path = url.standardizedFileURL.path
        // The playlist files that come with albums are not the user's playlists: a folder
        // holding the music library would turn every one of them into a playlist and
        // rewrite it.
        if let music = libraryManager?.folders.first(where: { PlaylistPath.folder(path, holds: $0.url.path) }) {
            NotificationManager.shared.addMessage(
                .warning,
                String(localized: "“\(url.lastPathComponent)” wasn't added: it holds the music folder “\(music.name)”. Choose the folder that holds only your playlists")
            )
            return
        }
        // A file under two playlist folders would be two playlists writing one file.
        if let other = folders.first(where: { $0.path != path && PlaylistPath.overlap($0.path, path) }) {
            NotificationManager.shared.addMessage(
                .warning,
                String(localized: "“\(url.lastPathComponent)” wasn't added: it is inside, or contains, the playlist folder “\(other.name)”")
            )
            return
        }
        do {
            _ = try database.addPlaylistFolder(path: path, bookmarkData: bookmarkData)
        } catch {
            Logger.error("Failed to add playlist folder \(url.path): \(error)")
            NotificationManager.shared.addMessage(.error, String(localized: "Couldn't add the playlist folder"))
            return
        }
        await syncAll(reason: "playlist folder added")
    }

    /// Forgets the folder. Its playlists stay in the app as ordinary playlists and its files
    /// are not touched.
    @MainActor
    func removeFolder(_ folder: PlaylistFolder) async {
        await enqueue { [self] in
            guard let database, let folderID = folder.id else { return }
            do {
                try database.removePlaylistFolder(id: folderID)
            } catch {
                Logger.error("Failed to remove playlist folder \(folder.path): \(error)")
                return
            }
            access.stopAccess(to: folder)
            reloadLinks()
            // Nothing about the playlists that were this folder's is the engine's any more.
            lockedPlaylistIDs = lockedPlaylistIDs.intersection(links.keys)
            reports = reports.filter { links[$0.key] != nil }
            declinedRemovals = declinedRemovals.filter { links[$0.key] != nil }
            examined.formIntersection(links.keys)
            if let pendingRemoval, links[pendingRemoval.playlistID] == nil {
                self.pendingRemoval = nil
            }
        }
    }

    // MARK: - Sync

    /// Brings every playlist folder and the app's playlists in step. Calls made while one
    /// runs wait their turn.
    @MainActor
    func syncAll(reason: String) async {
        await enqueue { [self] in
            await performSyncAll(reason: reason)
        }
    }

    @MainActor
    private func performSyncAll(reason: String) async {
        guard let database, isLibrarySettled else { return }

        reloadLinks()
        guard !folders.isEmpty else {
            lockedPlaylistIDs = []
            return
        }
        Logger.info("Syncing playlist folders (\(reason))")

        let reachable = folders.compactMap { folder in reachableURL(of: folder).map { (folder, $0) } }
        let context = await makeContext(playlistRoots: reachable.map(\.1.path))
        var locked = Set<UUID>()

        for folder in folders {
            let folderLinks = links.values.filter { $0.folderID == folder.id }
            guard let folderURL = reachable.first(where: { $0.0.id == folder.id })?.1 else {
                Logger.info("Playlist folder '\(folder.name)' is not available; its \(folderLinks.count) playlists are locked")
                locked.formUnion(folderLinks.map(\.playlistID))
                continue
            }

            // A listing that failed part-way says nothing about which files are gone.
            guard let files = await Task.detached(operation: { PlaylistFolderAccess.playlistFiles(in: folderURL) }).value else {
                Logger.warning("Playlist folder '\(folder.name)' could not be listed; left as it is")
                locked.formUnion(folderLinks.map(\.playlistID))
                continue
            }
            let filesByKey = Dictionary(files.map { (Self.key($0), $0) }) { first, _ in first }
            var missing: [PlaylistFileLink] = []

            for link in folderLinks {
                if filesByKey[Self.key(link.relativePath)] != nil {
                    _ = await process(link, in: folder, at: folderURL, context: context)
                } else {
                    missing.append(link)
                }
            }

            let linkedKeys = Set(folderLinks.map { Self.key($0.relativePath) })
            for file in files where !linkedKeys.contains(Self.key(file)) {
                await link(file, in: folder, at: folderURL, context: context, missing: &missing)
            }

            for link in missing {
                noteMissing(link, database: database)
            }
        }

        lockedPlaylistIDs = locked
    }

    /// Reads one linked file, repairs it, applies `edit` on top, writes it when it changed
    /// and sets the playlist to the result.
    /// - Returns: false when nothing was changed because the file could not be read or written.
    @MainActor
    private func process(
        _ link: PlaylistFileLink,
        in folder: PlaylistFolder,
        at folderURL: URL,
        context: SyncContext,
        edit: PlaylistFileEdit? = nil,
        confirmedRemoval: Bool = false
    ) async -> Bool {
        guard let database else { return false }
        let fileURL = folderURL.appendingPathComponent(link.relativePath)
        let stamp = context.stamp
        let wasExamined = examined.contains(link.playlistID)

        var settled: (original: Data, plan: PlaylistFilePlan)?
        for _ in 0..<Self.writeAttempts {
            let outcome = await Task.detached { () -> FileOutcome? in
                guard let original = Self.read(fileURL) else { return nil }
                let isUnchanged = link.contentHash == Self.hash(original) && link.libraryRevision == stamp
                if edit == nil, !confirmedRemoval, isUnchanged, wasExamined {
                    return .upToDate
                }
                let plan = PlaylistFilePlan.make(
                    file: original,
                    fileExtension: fileURL.pathExtension,
                    playlistDirectory: fileURL.deletingLastPathComponent().path,
                    library: context.library,
                    libraryComplete: context.libraryComplete,
                    fileExists: context.fileExists,
                    edit: edit,
                    confirmedRemoval: confirmedRemoval
                )
                // Another app may have saved the file while it was being worked out; what
                // is written must be built on what is there now.
                let isStillCurrent = plan.data == original || Self.read(fileURL) == original
                return .planned(original: original, plan: plan, isStillCurrent: isStillCurrent)
            }.value

            guard let outcome else {
                Logger.warning("Playlist file could not be read: \(fileURL.path)")
                return false
            }
            guard case .planned(let original, let plan, let isStillCurrent) = outcome else {
                forgetMiss(of: link, database: database)
                return true
            }
            if isStillCurrent {
                settled = (original, plan)
                break
            }
        }
        guard let (original, plan) = settled else {
            Logger.warning("Playlist file kept changing while it was read: \(fileURL.path)")
            return false
        }
        examined.insert(link.playlistID)

        let rewritesFile = plan.data != original
        if rewritesFile {
            Logger.info("Rewriting playlist file '\(link.relativePath)': \(plan.trackIDs.count) tracks")
            guard write(plan.data, over: original, to: fileURL, of: link, in: folder) else { return false }
        }

        do {
            try database.replacePlaylistTracks(playlistID: link.playlistID, trackIDs: plan.trackIDs)
            var updated = link
            updated.contentHash = Self.hash(plan.data)
            updated.libraryRevision = stamp
            updated.missingCount = 0
            try database.savePlaylistFileLink(updated)
            links[link.playlistID] = updated
        } catch {
            Logger.error("Failed to store playlist for \(fileURL.path): \(error)")
            return false
        }

        refreshPlaylist(link.playlistID, trackIDs: plan.trackIDs, database: database)
        record(plan.report, for: link.playlistID, fileName: fileURL.lastPathComponent, announce: rewritesFile && edit == nil)
        return true
    }

    /// Saves a playlist file, keeping a copy of the first version the app ever changed.
    @MainActor
    private func write(_ data: Data, over original: Data, to fileURL: URL, of link: PlaylistFileLink, in folder: PlaylistFolder) -> Bool {
        guard PlaylistFileBackup.keepOriginal(original, folder: folder, relativePath: link.relativePath) else { return false }
        do {
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            Logger.error("Failed to write playlist file \(fileURL.path): \(error)")
            NotificationManager.shared.addMessage(
                .error,
                String(localized: "Couldn't save the playlist file “\(fileURL.lastPathComponent)”")
            )
            return false
        }
    }

    /// A playlist file with no link yet: a file renamed outside the app, a playlist the
    /// app already holds under that name, or a new playlist.
    @MainActor
    private func link(
        _ relativePath: String,
        in folder: PlaylistFolder,
        at folderURL: URL,
        context: SyncContext,
        missing: inout [PlaylistFileLink]
    ) async {
        guard let database, let playlistManager, let folderID = folder.id else { return }
        let fileURL = folderURL.appendingPathComponent(relativePath)
        let name = fileURL.deletingPathExtension().lastPathComponent

        // Same content as a linked file that is no longer there: it was renamed or moved.
        let hash = await Task.detached { (try? Data(contentsOf: fileURL)).map(Self.hash) }.value
        if let hash, let index = missing.firstIndex(where: { $0.contentHash == hash }) {
            var moved = missing.remove(at: index)
            moved.relativePath = relativePath
            moved.missingCount = 0
            do {
                try database.savePlaylistFileLink(moved)
            } catch {
                Logger.error("Failed to follow renamed playlist file \(relativePath): \(error)")
                return
            }
            links[moved.playlistID] = moved
            playlistManager.renamePlaylistInApp(moved.playlistID, to: uniqueName(name, excluding: moved.playlistID))
            _ = await process(moved, in: folder, at: folderURL, context: context)
            return
        }

        // A playlist the app already holds under the file's name is the same playlist: an
        // earlier manual import, or one left behind when its folder was removed.
        let adopted = playlistManager.playlists.first { playlist in
            playlist.type == .regular && links[playlist.id] == nil
                && playlist.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }

        let playlistID: UUID
        if let adopted {
            playlistID = adopted.id
        } else {
            guard let created = await playlistManager.createPlaylistInApp(named: uniqueName(name, excluding: nil)) else { return }
            playlistID = created.id
        }

        let link = PlaylistFileLink(playlistID: playlistID, folderID: folderID, relativePath: relativePath)
        do {
            try database.savePlaylistFileLink(link)
        } catch {
            Logger.error("Failed to link playlist file \(relativePath): \(error)")
            return
        }
        links[playlistID] = link
        _ = await process(link, in: folder, at: folderURL, context: context)
    }

    /// The file is there again: an earlier sync that did not find it no longer counts.
    @MainActor
    private func forgetMiss(of link: PlaylistFileLink, database: DatabaseManager) {
        guard link.missingCount != 0 else { return }
        var found = link
        found.missingCount = 0
        try? database.savePlaylistFileLink(found)
        links[link.playlistID] = found
    }

    @MainActor
    private func noteMissing(_ link: PlaylistFileLink, database: DatabaseManager) {
        var updated = link
        updated.missingCount += 1

        guard updated.missingCount >= Self.missingSyncsBeforeRemoval else {
            try? database.savePlaylistFileLink(updated)
            links[link.playlistID] = updated
            return
        }

        Logger.info("Playlist file '\(link.relativePath)' was deleted outside the app; removing its playlist")
        links[link.playlistID] = nil
        reports[link.playlistID] = nil
        if pendingRemoval?.playlistID == link.playlistID {
            pendingRemoval = nil
        }
        playlistManager?.deletePlaylistInApp(link.playlistID)
    }

    // MARK: - Edits Made In The App

    /// Applies an edit made in the app to the playlist's file, then sets the playlist to
    /// what the file now holds.
    /// - Returns: false when the file could not be reached; nothing changed then.
    @MainActor
    func apply(_ edit: PlaylistFileEdit, to playlistID: UUID, announcingFailure: Bool = true) async -> Bool {
        await enqueue { [self] in
            guard let link = links[playlistID],
                  let folder = folders.first(where: { $0.id == link.folderID }),
                  let folderURL = reachableURL(of: folder) else {
                if announcingFailure { announceUnavailable(playlistID) }
                return false
            }
            let context = await makeContext(playlistRoots: [folderURL.path])
            let done = await process(link, in: folder, at: folderURL, context: context, edit: edit)
            if !done, announcingFailure { announceUnavailable(playlistID) }
            return done
        }
    }

    /// Writes other tracks over the lines that name these files, by absolute path, and touches
    /// nothing else: unlike `apply`, it looks no entry up in the library, so a scan may be
    /// running. The app's playlist is the caller's to change; the next sync compares the two.
    /// - Returns: false when the file could not be read or written.
    @MainActor
    func replaceEntries(_ replacements: [String: PlaylistLibraryTrack], in playlistID: UUID) async -> Bool {
        await enqueue { [self] in
            guard let link = links[playlistID],
                  let folder = folders.first(where: { $0.id == link.folderID }),
                  let folderURL = reachableURL(of: folder) else { return false }
            let fileURL = folderURL.appendingPathComponent(link.relativePath)

            for _ in 0..<Self.writeAttempts {
                let change = await Task.detached { () -> (original: Data, updated: Data?, isStillCurrent: Bool)? in
                    guard let original = Self.read(fileURL) else { return nil }
                    let updated = PlaylistFileReplacement.apply(
                        replacements,
                        to: original,
                        fileExtension: fileURL.pathExtension,
                        playlistDirectory: fileURL.deletingLastPathComponent().path
                    )
                    return (original, updated, updated == nil || Self.read(fileURL) == original)
                }.value

                guard let change else { return false }
                guard change.isStillCurrent else { continue }
                guard let updated = change.updated else { return true }
                Logger.info("Replacing entries of playlist file '\(link.relativePath)'")
                guard write(updated, over: change.original, to: fileURL, of: link, in: folder) else { return false }

                // The hash tells the file again if it is renamed; without a revision the next
                // sync still compares it with the library.
                var written = link
                written.contentHash = Self.hash(updated)
                written.libraryRevision = nil
                do {
                    try database?.savePlaylistFileLink(written)
                    links[playlistID] = written
                } catch {
                    Logger.error("Failed to store the link of \(fileURL.path): \(error)")
                }
                return true
            }
            return false
        }
    }

    /// Renames the playlist's file to match a new playlist name.
    /// - Returns: false when the folder cannot be reached or a file of that name exists.
    @MainActor
    func renameFile(of playlistID: UUID, to name: String) async -> Bool {
        await enqueue { [self] in
            guard let database, let link = links[playlistID],
                  let folder = folders.first(where: { $0.id == link.folderID }),
                  let folderURL = reachableURL(of: folder) else {
                announceUnavailable(playlistID)
                return false
            }

            let oldURL = folderURL.appendingPathComponent(link.relativePath)
            let fileName = Self.fileName(for: name)
            guard !fileName.isEmpty else {
                announceRenameFailure(playlistID)
                return false
            }
            let newURL = oldURL.deletingLastPathComponent()
                .appendingPathComponent(fileName)
                .appendingPathExtension(oldURL.pathExtension)
            guard Self.key(newURL.path) != Self.key(oldURL.path) else { return true }

            guard !FileManager.default.fileExists(atPath: newURL.path) else {
                NotificationManager.shared.addMessage(
                    .warning,
                    String(localized: "A playlist file named “\(newURL.lastPathComponent)” already exists")
                )
                return false
            }

            do {
                try FileManager.default.moveItem(at: oldURL, to: newURL)
                var updated = link
                updated.relativePath = String(newURL.path.dropFirst(folderURL.path.count + 1))
                try database.savePlaylistFileLink(updated)
                links[playlistID] = updated
                return true
            } catch {
                Logger.error("Failed to rename playlist file \(oldURL.path): \(error)")
                announceRenameFailure(playlistID)
                return false
            }
        }
    }

    /// Moves the playlist's file to the Trash and forgets the link.
    /// - Returns: false when the folder cannot be reached; the playlist must then stay.
    @MainActor
    func trashFile(of playlistID: UUID) async -> Bool {
        await enqueue { [self] in
            guard let database, let link = links[playlistID],
                  let folder = folders.first(where: { $0.id == link.folderID }),
                  let folderURL = reachableURL(of: folder) else {
                announceUnavailable(playlistID)
                return false
            }

            let fileURL = folderURL.appendingPathComponent(link.relativePath)
            do {
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    try FileManager.default.trashItem(at: fileURL, resultingItemURL: nil)
                }
                try database.deletePlaylistFileLink(playlistID: playlistID)
            } catch {
                Logger.error("Failed to move playlist file to the Trash \(fileURL.path): \(error)")
                return false
            }
            links[playlistID] = nil
            reports[playlistID] = nil
            return true
        }
    }

    /// Gives a playlist just created in the app a file in the first playlist folder.
    /// - Returns: false when there is no reachable playlist folder; the playlist is then
    ///   an ordinary one.
    @MainActor
    func createFile(for playlist: Playlist) async -> Bool {
        await enqueue { [self] in
            guard let database, !folders.isEmpty else { return false }
            guard let (folder, folderURL) = folders.lazy.compactMap({ folder in
                      self.reachableURL(of: folder).map { (folder, $0) }
                  }).first,
                  let folderID = folder.id else {
                NotificationManager.shared.addMessage(
                    .warning,
                    String(localized: "“\(playlist.name)” has no playlist file: no playlist folder is available right now")
                )
                return false
            }

            let baseName = Self.fileName(for: playlist.name)
            guard !baseName.isEmpty else { return false }
            var fileURL = folderURL.appendingPathComponent(baseName).appendingPathExtension("m3u8")
            var suffix = 2
            while FileManager.default.fileExists(atPath: fileURL.path) {
                fileURL = folderURL.appendingPathComponent("\(baseName) \(suffix)").appendingPathExtension("m3u8")
                suffix += 1
            }

            let data = M3UDocument().serialized(fileExtension: "m3u8")
            do {
                try data.write(to: fileURL, options: .atomic)
                var link = PlaylistFileLink(playlistID: playlist.id, folderID: folderID, relativePath: fileURL.lastPathComponent)
                link.contentHash = Self.hash(data)
                try database.savePlaylistFileLink(link)
                links[playlist.id] = link
                return true
            } catch {
                Logger.error("Failed to create playlist file \(fileURL.path): \(error)")
                return false
            }
        }
    }

    // MARK: - Removal Confirmation

    /// The user agreed to drop the entries `pendingRemoval` listed.
    @MainActor
    func confirmRemoval(for playlistID: UUID) async {
        pendingRemoval = nil
        await enqueue { [self] in
            guard let link = links[playlistID],
                  let folder = folders.first(where: { $0.id == link.folderID }),
                  let folderURL = reachableURL(of: folder) else { return }
            let context = await makeContext(playlistRoots: [folderURL.path])
            _ = await process(link, in: folder, at: folderURL, context: context, confirmedRemoval: true)
        }
    }

    /// The user wants those entries kept; the question is not asked again for the same ones.
    @MainActor
    func declineRemoval() {
        guard let pendingRemoval else { return }
        declinedRemovals[pendingRemoval.playlistID] = pendingRemoval.entries
        self.pendingRemoval = nil
    }

    // MARK: - Private

    private struct SyncContext: @unchecked Sendable {
        let library: PlaylistLibraryIndex
        let revision: String
        let libraryComplete: Bool
        let fileExists: (String) -> Bool?

        /// What a stored link is compared with to tell whether a file needs another look: the
        /// library, and whether it could be trusted to be whole.
        var stamp: String { libraryComplete ? revision : revision + "-incomplete" }
    }

    private enum FileOutcome {
        case upToDate
        case planned(original: Data, plan: PlaylistFilePlan, isStillCurrent: Bool)
    }

    private static let writeAttempts = 3

    /// The file's bytes. An empty read is taken once more after a moment: another app
    /// saving in place empties the file before it fills it.
    private static func read(_ fileURL: URL) -> Data? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        guard data.isEmpty else { return data }
        Thread.sleep(forTimeInterval: 0.3)
        return try? Data(contentsOf: fileURL)
    }

    /// Runs `work` after every piece of work queued before it, so no two touch a file or a
    /// playlist at once.
    @MainActor
    private func enqueue<T>(_ work: @escaping @MainActor () async -> T) async -> T {
        let previous = tail
        let task = Task { @MainActor () -> T in
            await previous?.value
            return await work()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }

    @MainActor
    private func reloadLinks() {
        guard let database else { return }
        folders = database.playlistFolders()
        links = Dictionary(database.playlistFileLinks().map { ($0.playlistID, $0) }) { first, _ in first }
    }

    @MainActor
    private func reachableURL(of folder: PlaylistFolder) -> URL? {
        let url = access.url(for: folder) { [self] newURL, bookmark in
            guard let database, let folderID = folder.id else { return }
            do {
                try database.updatePlaylistFolder(id: folderID, path: newURL.path, bookmarkData: bookmark)
                folders = database.playlistFolders()
            } catch {
                Logger.error("Failed to record the new location of playlist folder '\(folder.name)': \(error)")
            }
        }
        guard let url, PlaylistFolderAccess.isReachable(url) else { return nil }
        return url
    }

    /// The library as playlist files see it, and what can be trusted about it right now.
    @MainActor
    private func makeContext(playlistRoots: [String]) async -> SyncContext {
        guard let database, let libraryManager else {
            return SyncContext(library: PlaylistLibraryIndex(tracks: []), revision: "", libraryComplete: false) { _ in nil }
        }

        let revision = await Task.detached { database.playlistLibraryRevision() }.value
        let index: PlaylistLibraryIndex
        if let cachedLibrary, cachedLibrary.revision == revision {
            index = cachedLibrary.index
        } else {
            index = await Task.detached { PlaylistLibraryIndex(tracks: database.tracksForPlaylistFiles()) }.value
            cachedLibrary = (revision, index)
        }

        let musicFolders = libraryManager.folders.map(\.url)
        let reachableMusicFolders = musicFolders.filter(PlaylistFolderAccess.isReachable)
        let complete = isLibrarySettled && !index.isEmpty
            && !musicFolders.isEmpty && reachableMusicFolders.count == musicFolders.count

        return SyncContext(
            library: index,
            revision: revision,
            libraryComplete: complete,
            fileExists: PlaylistFolderAccess.fileExistence(readableRoots: reachableMusicFolders.map(\.path) + playlistRoots)
        )
    }

    /// Brings the manager's copy of the playlist in step with what was just stored. A playlist
    /// whose tracks are not loaded only needs its count: the tracks load when it is opened.
    @MainActor
    private func refreshPlaylist(_ playlistID: UUID, trackIDs: [Int64], database: DatabaseManager) {
        guard let playlistManager,
              let index = playlistManager.playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        let loaded = playlistManager.playlists[index].tracks.compactMap(\.trackId)
        if loaded.isEmpty {
            guard playlistManager.playlists[index].trackCount != trackIDs.count else { return }
        } else {
            guard loaded != trackIDs else { return }
            playlistManager.playlists[index].tracks = database.loadTracksForPlaylist(playlistID)
        }
        playlistManager.playlists[index].trackCount = trackIDs.count
        playlistManager.playlists[index].dateModified = Date()
    }

    @MainActor
    private func record(_ report: PlaylistFileReport, for playlistID: UUID, fileName: String, announce: Bool) {
        reports[playlistID] = report.isEmpty ? nil : report

        if report.needsConfirmation {
            if pendingRemoval == nil, declinedRemovals[playlistID] != report.removed {
                let name = playlistManager?.playlists.first { $0.id == playlistID }?.name ?? fileName
                pendingRemoval = PendingRemoval(playlistID: playlistID, playlistName: name, entries: report.removed)
            }
            return
        }

        let removed = report.removed.count + report.duplicates.count
        guard announce, !report.relinked.isEmpty || removed > 0 else { return }
        NotificationManager.shared.addMessage(
            .info,
            String(localized: "Playlist file “\(fileName)” repaired: \(report.relinked.count) relinked, \(removed) removed, \(report.held.count) left as written")
        )
    }

    @MainActor
    private func announceUnavailable(_ playlistID: UUID) {
        let name = playlistManager?.playlists.first { $0.id == playlistID }?.name ?? ""
        NotificationManager.shared.addMessage(
            .warning,
            String(localized: "“\(name)” can't be changed: its playlist file isn't available right now")
        )
    }

    @MainActor
    private func announceRenameFailure(_ playlistID: UUID) {
        let name = playlistManager?.playlists.first { $0.id == playlistID }?.name ?? ""
        NotificationManager.shared.addMessage(
            .warning,
            String(localized: "“\(name)” keeps its name: its playlist file couldn't be renamed")
        )
    }

    /// A playlist name no other playlist carries.
    @MainActor
    private func uniqueName(_ name: String, excluding playlistID: UUID?) -> String {
        let taken = Set((playlistManager?.playlists ?? []).filter { $0.id != playlistID }.map { $0.name.lowercased() })
        guard taken.contains(name.lowercased()) else { return name }
        var suffix = 2
        while taken.contains("\(name) \(suffix)".lowercased()) {
            suffix += 1
        }
        return "\(name) \(suffix)"
    }

    /// A playlist name as a file name: no path separators.
    private static func fileName(for playlistName: String) -> String {
        playlistName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func key(_ path: String) -> String {
        PlaylistPath.normalized(path).lowercased()
    }

    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
