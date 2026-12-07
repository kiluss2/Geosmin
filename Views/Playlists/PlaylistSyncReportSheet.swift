import SwiftUI

/// What the last sync changed in a playlist file, and what it left alone, entry by entry.
struct PlaylistSyncReportSheet: View {
    let fileName: String
    let report: PlaylistFileReport
    /// Removes the entries a sync held back for the user's word.
    let onConfirmRemoval: () -> Void

    @Environment(\.dismiss)
    private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Playlist file “\(fileName)”")
                .font(.headline)
                .padding()

            List {
                if !report.relinked.isEmpty {
                    Section("Found again in a new place (\(report.relinked.count))") {
                        ForEach(report.relinked.indices, id: \.self) { index in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(report.relinked[index].from)
                                    .foregroundStyle(.secondary)
                                Text(report.relinked[index].to)
                            }
                        }
                    }
                }
                entries(
                    report.needsConfirmation
                        ? String(localized: "No longer found, not removed yet (\(report.removed.count))")
                        : String(localized: "No longer found, removed (\(report.removed.count))"),
                    report.removed
                )
                entries(String(localized: "Listed twice, removed (\(report.duplicates.count))"), report.duplicates)
                entries(String(localized: "Not sure, left as written (\(report.held.count))"), report.held)
                entries(String(localized: "On another drive, other devices won't find them (\(report.notPortable.count))"), report.notPortable)
            }
            .font(.callout)
            .textSelection(.enabled)

            HStack {
                if report.needsConfirmation {
                    Button("Remove These \(report.removed.count) Entries", role: .destructive) {
                        onConfirmRemoval()
                        dismiss()
                    }
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 620, height: 460)
    }

    @ViewBuilder
    private func entries(_ title: String, _ lines: [String]) -> some View {
        if !lines.isEmpty {
            Section(title) {
                ForEach(lines.indices, id: \.self) { index in
                    Text(lines[index])
                }
            }
        }
    }
}
