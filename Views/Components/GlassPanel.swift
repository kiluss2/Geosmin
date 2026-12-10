import SwiftUI

/// Gap between a floating glass panel and the window edges or its neighbors.
let glassPanelInset: CGFloat = 10
let glassPanelCornerRadius: CGFloat = 18

private struct IsInGlassPanelKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a floating glass panel (the main sidebar and the side panel on macOS 26),
    /// where list headers drop their opaque band and the hairline under them.
    var isInGlassPanel: Bool {
        get { self[IsInGlassPanelKey.self] }
        set { self[IsInGlassPanelKey.self] = newValue }
    }
}

/// The hairline under a panel's header; hidden inside a glass panel, where the header
/// sits on the same glass as the list.
struct PanelHeaderDivider: View {
    @Environment(\.isInGlassPanel)
    private var isInGlassPanel

    var body: some View {
        if !isInGlassPanel {
            Divider()
        }
    }
}

extension View {
    /// Floats the view on a rounded Liquid Glass panel (macOS 26+). With `extendsToTop`, the
    /// glass reaches up under the toolbar to the window's top edge, as the App Store sidebar
    /// does, while the content stays below the toolbar.
    @ViewBuilder
    func glassPanel(extendsToTop: Bool) -> some View {
        if #available(macOS 26.0, *) {
            let shape = RoundedRectangle(cornerRadius: glassPanelCornerRadius, style: .continuous)
            self
                .environment(\.isInGlassPanel, true)
                .clipShape(
                    extendsToTop
                        ? AnyShape(UnevenRoundedRectangle(
                            bottomLeadingRadius: glassPanelCornerRadius,
                            bottomTrailingRadius: glassPanelCornerRadius,
                            style: .continuous
                        ))
                        : AnyShape(shape)
                )
                .background {
                    Color.clear
                        .glassEffect(.regular, in: shape)
                        .padding(.top, extendsToTop ? glassPanelInset : 0)
                        .ignoresSafeArea(.container, edges: extendsToTop ? .top : [])
                }
        } else {
            self
        }
    }
}
