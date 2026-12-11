import SwiftUI
import AppKit

struct SearchInputField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var fontSize: CGFloat
    /// Each change of this number moves the focus into the field.
    var focusRequest = 0
    
    init(
        text: Binding<String>,
        placeholder: String = "Search...",
        fontSize: CGFloat = 12,
        focusRequest: Int = 0
    ) {
        self._text = text
        self.placeholder = placeholder
        self.fontSize = fontSize
        self.focusRequest = focusRequest
    }
    
    func makeNSView(context: Context) -> NSSearchField {
        let searchField = ClickAwaySearchField()
        searchField.placeholderString = placeholder
        searchField.delegate = context.coordinator
        searchField.bezelStyle = .roundedBezel
        searchField.controlSize = fontSize <= 11 ? .mini : .small
        searchField.focusRingType = .default
        searchField.font = .systemFont(ofSize: fontSize)
        searchField.wantsLayer = true
        searchField.layer?.shadowOpacity = 0
        
        return searchField
    }
    
    func updateNSView(_ nsView: NSSearchField, context: Context) {
        nsView.stringValue = text
        nsView.placeholderString = placeholder
        
        if focusRequest != context.coordinator.lastFocusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
            }
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: SearchInputField
        var lastFocusRequest: Int
        
        init(_ parent: SearchInputField) {
            self.parent = parent
            self.lastFocusRequest = parent.focusRequest
        }
        
        func controlTextDidChange(_ obj: Notification) {
            if let searchField = obj.object as? NSSearchField {
                parent.text = searchField.stringValue
            }
        }
        
        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            // Handle Escape key to clear focus
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                control.window?.makeFirstResponder(nil)
                return true
            }
            return false
        }
    }
}

/// A search field that gives up the focus when a click lands outside it. AppKit only moves
/// the focus when the clicked view takes it, and most of the app's SwiftUI views don't.
private final class ClickAwaySearchField: NSSearchField {
    private var clickMonitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = window == nil ? nil : NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            self?.endEditing(ifClickedAwayBy: event)
            return event
        }
    }

    private func endEditing(ifClickedAwayBy event: NSEvent) {
        guard currentEditor() != nil, let clickedWindow = event.window else { return }

        if clickedWindow === window {
            guard !bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        } else {
            // In full screen the toolbar is a window of its own, so a click in the content
            // comes from another window. Popovers and panels never count.
            guard clickedWindow.canBecomeMain else { return }
        }
        window?.makeFirstResponder(nil)
    }
}

// MARK: - Preview
#Preview {
    @Previewable @State var searchText = ""
    
    VStack(spacing: 20) {
        SearchInputField(
            text: $searchText,
            placeholder: "Search library...",
            fontSize: 12
        )
        .frame(width: 280)
        
        Text("Search text: \(searchText)")
            .foregroundColor(.secondary)
    }
    .padding()
    .frame(width: 400, height: 200)
}
