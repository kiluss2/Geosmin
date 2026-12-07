import SwiftUI

/// Settings > Library: the folders whose `.m3u` / `.m3u8` files are shown as playlists.
struct PlaylistFoldersSection: View {
    @ObservedObject var sync: PlaylistFolderSync
    @State private var folderToRemove: PlaylistFolder?
    @State private var showingRemoveConfirmation = false

    var body: some View {
        Section {
            ForEach(sync.folders) { folder in
                PlaylistFolderRow(
                    folder: folder,
                    playlistCount: sync.playlistCount(in: folder),
                    isAvailable: sync.isAvailable(folder)
                ) {
                    folderToRemove = folder
                    showingRemoveConfirmation = true
                }
            }

            HStack {
                Button("Show Original Files", systemImage: "clock.arrow.circlepath", action: sync.revealBackups)
                    .help("Each playlist file as it was before Petrichor first changed it")

                Spacer()

                Button("Add Folder", systemImage: "plus", action: sync.presentAddFolderPanel)
                    .tint(.accentColor)
            }
            .buttonStyle(.bordered)
        } header: {
            Text("Playlist Folders")
        } footer: {
            Text("The .m3u and .m3u8 files in these folders appear as playlists. Changes made in Petrichor are saved to the files, and changes made to the files appear in Petrichor.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .alert("Remove Playlist Folder", isPresented: $showingRemoveConfirmation, presenting: folderToRemove) { folder in
            Button("Cancel", role: .cancel) { }
            Button("Remove", role: .destructive) {
                Task { await sync.removeFolder(folder) }
            }
        } message: { folder in
            Text("Petrichor stops following “\(folder.name)”. Its playlists stay in Petrichor and its files are not changed.")
        }
    }
}
