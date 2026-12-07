import SwiftUI

/// Asks before a sync drops an unusually large part of a playlist file: so many missing
/// entries more often mean a library that did not load than a playlist that is wrong.
struct PlaylistRemovalConfirmation: ViewModifier {
    @ObservedObject var sync: PlaylistFolderSync

    private static let listedEntries = 8

    private var isPresented: Binding<Bool> {
        Binding(
            get: { sync.pendingRemoval != nil },
            set: { if !$0 { sync.declineRemoval() } }
        )
    }

    func body(content: Content) -> some View {
        content.alert(title, isPresented: isPresented, presenting: sync.pendingRemoval) { pending in
            Button("Remove", role: .destructive) {
                Task { await sync.confirmRemoval(for: pending.playlistID) }
            }
            Button("Keep", role: .cancel) { sync.declineRemoval() }
        } message: { pending in
            Text(message(for: pending))
        }
    }

    private var title: String {
        guard let pending = sync.pendingRemoval else { return "" }
        return String(localized: "Remove \(pending.entries.count) entries from “\(pending.playlistName)”?")
    }

    private func message(for pending: PlaylistFolderSync.PendingRemoval) -> String {
        let listed = pending.entries.prefix(Self.listedEntries).joined(separator: "\n")
        let more = pending.entries.count - Self.listedEntries
        let rest = more > 0 ? "\n" + String(localized: "and \(more) more") : ""
        return String(localized: "Their files are no longer in your library. If a drive or folder is missing right now, keep them.") + "\n\n" + listed + rest
    }
}
