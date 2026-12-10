import SwiftUI

private struct IsInScrollHeaderBarKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a header the list scrolls under (macOS 26), where list headers drop
    /// their opaque band.
    var isInScrollHeaderBar: Bool {
        get { self[IsInScrollHeaderBarKey.self] }
        set { self[IsInScrollHeaderBarKey.self] = newValue }
    }
}

extension View {
    /// Puts `header` above a scrolling list. On macOS 26 the list fades out under the header,
    /// with no band or hairline; before, the header sits on its opaque band with a hairline
    /// below it. The fade replaces the system edge effect, which blurs a colored row into a
    /// smear and, on a column narrower than the window, ends in a hard line.
    @ViewBuilder
    func scrollHeaderBar<Header: View>(@ViewBuilder _ header: () -> Header) -> some View {
        if #available(macOS 26.0, *) {
            self
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .scrollEdgeEffectHidden(true, for: .top)
                .mask { ScrollHeaderFade() }
                .safeAreaInset(edge: .top, spacing: 0) {
                    header()
                        .environment(\.isInScrollHeaderBar, true)
                }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header()
                Divider()
                self
            }
        }
    }
}

extension View {
    /// Blurs what scrolls under the toolbar (macOS 26+), as the App Store does.
    @ViewBuilder
    func scrollEdgeEffectStyleSoftTop() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

/// A hairline that only macOS 15 draws; on macOS 26 the regions are told apart without one.
struct PreGlassDivider: View {
    var body: some View {
        if #unavailable(macOS 26.0) {
            Divider()
        }
    }
}

/// Shows a list below its header and fades it out over the header's last points. The list's
/// rows at rest start below the fade, so only scrolled rows pass through it.
private struct ScrollHeaderFade: View {
    private let fadeHeight: CGFloat = 8

    var body: some View {
        Color.black
            .overlay(alignment: .top) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: fadeHeight)
                    .offset(y: -fadeHeight)
            }
            // The list goes on under the floating player bar.
            .ignoresSafeArea(.container, edges: .bottom)
    }
}
