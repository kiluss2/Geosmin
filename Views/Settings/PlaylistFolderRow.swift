import SwiftUI

/// One playlist folder in Settings.
struct PlaylistFolderRow: View {
    let folder: PlaylistFolder
    let playlistCount: Int
    let isAvailable: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isAvailable ? Icons.folderFill : "externaldrive.badge.xmark")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(folder.name)
                    .lineLimit(1)
                Text(folder.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(folder.path)
            }

            Spacer(minLength: 8)

            Text(isAvailable ? String(localized: "\(playlistCount) playlists") : String(localized: "Not available"))
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Remove “\(folder.name)”", systemImage: Icons.minusCircleFill, action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Stop following this folder")
        }
    }
}
