import SwiftUI

/// Under a playlist's title: the file it mirrors, whether that file can be reached, and a
/// way to see what the last sync repaired or could not resolve in it.
struct PlaylistFileStatusView: View {
    let playlistID: UUID
    @ObservedObject var sync: PlaylistFolderSync
    @State private var showingReport = false

    var body: some View {
        if let fileName = sync.fileName(of: playlistID) {
            HStack(spacing: 8) {
                if sync.isLocked(playlistID) {
                    Label("Playlist folder not available. This playlist can't be changed.", systemImage: "externaldrive.badge.xmark")
                } else {
                    Label(fileName, systemImage: "doc.text")
                }

                if let report = sync.reports[playlistID] {
                    Button("Details…") { showingReport = true }
                        .buttonStyle(.link)
                        .sheet(isPresented: $showingReport) {
                            PlaylistSyncReportSheet(fileName: fileName, report: report) {
                                Task { await sync.confirmRemoval(for: playlistID) }
                            }
                        }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 2)
        }
    }
}
