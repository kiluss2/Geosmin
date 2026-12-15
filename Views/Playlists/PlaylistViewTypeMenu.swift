import SwiftUI

/// Chooses how a playlist lists its songs. The button shows the current choice and sits
/// beside the sort menu, with the same look.
struct PlaylistViewTypeMenu: View {
    @Binding var viewType: PlaylistViewType

    var body: some View {
        Menu {
            Picker("View as", selection: $viewType) {
                ForEach(PlaylistViewType.allCases) { type in
                    Label(type.displayName, systemImage: type.icon)
                        .tag(type)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: viewType.icon)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .accessibilityLabel("View as")
                .accessibilityValue(viewType.displayName)
        }
        .sortMenuChrome(help: String(localized: "View as"))
    }
}
