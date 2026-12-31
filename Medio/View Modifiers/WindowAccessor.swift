import SwiftUI

struct WindowAccessor: NSViewRepresentable {
    var appearance: NSAppearance

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { view.window?.appearance = appearance }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        view.window?.appearance = appearance
    }
}
