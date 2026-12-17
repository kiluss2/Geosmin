import SwiftUI

/// Settings > General: makes Geosmin the app that opens the chosen file types.
struct DefaultPlayerSection: View {
    @ObservedObject var manager: DefaultPlayerManager

    var body: some View {
        Section {
            ForEach(manager.types) { type in
                DefaultPlayerRow(
                    type: type,
                    app: manager.defaultApps[type.id],
                    isDefault: manager.isDefault(for: type),
                    isSelected: Binding(
                        get: { manager.selection.contains(type.id) },
                        set: { manager.setSelected($0, type) }
                    )
                )
                .disabled(manager.isAsking)
            }

            HStack {
                Button("Select All", action: manager.selectAll)
                    .disabled(manager.isAsking || manager.selection.count == manager.selectableTypes.count)

                status
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)

                if manager.isAsking {
                    Button("Stop", action: manager.stopAsking)
                        .help("Don't ask about the remaining file types")
                        .disabled(manager.isStopping)
                } else {
                    Button("Make Default") {
                        Task { await manager.makeDefaultForSelection() }
                    }
                    .tint(.accentColor)
                    .disabled(manager.selection.isEmpty)
                }
            }
            .buttonStyle(.bordered)
        } header: {
            Text("Default Player")
        } footer: {
            Text("The selected file types open in Geosmin when you double-click them in Finder. macOS asks you to confirm each one.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear(perform: manager.refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // The default may have been changed in Finder meanwhile.
            manager.refresh()
        }
    }

    @ViewBuilder private var status: some View {
        if let type = manager.typeBeingAsked {
            Text("Waiting for your answer about \(type.name)")
        } else if !manager.failedTypes.isEmpty {
            Text("macOS couldn't change \(manager.failedTypes.map(\.name).formatted(.list(type: .and)))")
        } else {
            Text(verbatim: "")
        }
    }
}

/// One file type and the app that opens it now.
private struct DefaultPlayerRow: View {
    let type: OpenableFileType
    let app: URL?
    let isDefault: Bool
    @Binding var isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            // A type Geosmin already opens has nothing to ask for, so it reads as done.
            Toggle(isOn: isDefault ? .constant(true) : $isSelected) {
                HStack(spacing: 6) {
                    Text(type.name)
                    Text(type.fileExtensions.map { ".\($0)" }.joined(separator: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)
            .disabled(isDefault)

            Spacer(minLength: 8)

            if let app {
                Text(FileManager.default.displayName(atPath: app.path).replacing(/\.app$/, with: ""))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(isDefault ? Text("Geosmin already opens these files") : Text("This app opens these files now"))
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                    .resizable()
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)
            } else {
                Text("No app")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
