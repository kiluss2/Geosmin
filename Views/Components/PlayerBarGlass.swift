import SwiftUI

/// Corner radius of the floating player bar on macOS 26+.
let playerBarGlassCornerRadius: CGFloat = 26

/// Artwork corners in the player bar: concentric with the glass bar on macOS 26+
/// (bar radius minus the 10pt inset around the artwork).
var playerBarArtworkCornerRadius: CGFloat {
    if #available(macOS 26.0, *) { return playerBarGlassCornerRadius - 10 }
    return 5
}

extension View {
    /// Turns the main player bar into a floating Liquid Glass panel on macOS 26+,
    /// washed with `tint` (the artwork color) when there is one. Earlier releases
    /// keep the full-width bar and its own backdrop, so nothing changes there.
    @ViewBuilder
    func playerBarGlass(tint: Color?) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                .regular.tint(tint),
                in: RoundedRectangle(cornerRadius: playerBarGlassCornerRadius, style: .continuous)
            )
        } else {
            self
        }
    }

    /// Backdrop of the play/pause button: tinted glass on macOS 26+, a filled
    /// circle with a soft shadow before.
    @ViewBuilder
    func playerBarPlayButtonBackground(tint: Color) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(), in: Circle())
        } else {
            background(
                Circle()
                    .fill(tint)
                    .shadow(color: tint.opacity(0.3), radius: 6, x: 0, y: 3)
            )
        }
    }

    /// Backdrop of the round buttons on the right of the player bar. On the glass
    /// bar an idle button is just its icon, and an active toggle (queue or lyrics
    /// shown) becomes tinted glass.
    @ViewBuilder
    func playerBarButtonBackground(isActive: Bool = false, tint: Color = .accentColor) -> some View {
        if #available(macOS 26.0, *) {
            if isActive {
                glassEffect(.regular.tint(tint).interactive(), in: Circle())
            } else {
                self
            }
        } else {
            background(Circle().fill(isActive ? tint : Color.secondary.opacity(0.1)))
        }
    }

    /// Small floating label (the volume percentage while dragging).
    @ViewBuilder
    func playerBarTooltipBackground() -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular, in: Capsule())
        } else {
            background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(radius: 2)
            )
        }
    }
}
