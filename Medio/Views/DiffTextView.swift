import SwiftUI
import AppKit

struct DiffTextView: NSViewRepresentable {
    let session: ComparisonSession
    let side: DiffSide
    let comparison: Comparison
    let current: Int?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    func makeCoordinator() -> Coordinator { Coordinator(session: session, side: side) }

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let gutter = LineNumberView()
        let scroll = NSScrollView()
        let editor = CustomTextView()
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        editor.textColor = .textColor
        editor.textContainerInset = NSSize(width: 6, height: 15)
        editor.minSize = .zero
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.containerSize = editor.maxSize
        editor.textContainer?.widthTracksTextView = true
        editor.drawsBackground = false
        editor.delegate = context.coordinator
        editor.onFocus = { [weak session, side] in session?.didFocus(side) }
        editor.setAccessibilityLabel(side == .left ? "Original text" : "Revised text")

        scroll.documentView = editor
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        gutter.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(gutter)
        container.addSubview(scroll)
        NSLayoutConstraint.activate([
            gutter.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            gutter.topAnchor.constraint(equalTo: container.topAnchor),
            gutter.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            gutter.widthAnchor.constraint(equalToConstant: 58),
            scroll.leadingAnchor.constraint(equalTo: gutter.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: container.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        gutter.editor = editor
        gutter.side = side
        context.coordinator.gutter = gutter
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.scrolled),
                                               name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        session.attach(editor, side: side)
        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        // AppKit adjusts temporary ranges as text changes. Keep the last
        // decoration in place until a complete pair of results is ready.
        guard !session.isUpdating, let gutter = context.coordinator.gutter, let editor = gutter.editor,
              let layout = editor.layoutManager else { return }
        let lines = comparison.lines(on: side)
        let active = current.map { comparison.changes[$0].lines(on: side) }
        gutter.lines = lines
        gutter.active = active
        gutter.needsDisplay = true

        // Temporary attributes never enter the text storage, pasteboard, or undo stack.
        let range = NSRange(location: 0, length: editor.string.utf16.count)
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: range)
        layout.removeTemporaryAttribute(.underlineStyle, forCharacterRange: range)
        let tint: NSColor = side == .left ? .systemRed : .systemGreen
        let strong = contrast == .increased || scheme == .dark
        for line in lines where line.isDifferent && NSMaxRange(line.range) <= NSMaxRange(range) {
            let selected = active?.contains(line.lineNumber) == true
            let wash = tint.withAlphaComponent(selected ? 0.19 : 0.08)
            layout.addTemporaryAttribute(.backgroundColor, value: wash, forCharacterRange: line.range)
            for word in line.wordDiffs where word.range.length > 0 && NSMaxRange(word.range) <= NSMaxRange(range) {
                let fill = tint.withAlphaComponent(strong ? 0.38 : 0.24)
                let style: NSUnderlineStyle = side == .left ? [.single, .patternDot] : .single
                layout.addTemporaryAttributes([.backgroundColor: fill, .underlineStyle: style.rawValue],
                                              forCharacterRange: word.range)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        weak var gutter: LineNumberView?
        let session: ComparisonSession
        let side: DiffSide

        init(session: ComparisonSession, side: DiffSide) {
            self.session = session
            self.side = side
        }

        func textDidChange(_ notification: Notification) {
            session.edited()
        }

        @objc func scrolled() {
            gutter?.needsDisplay = true
            session.scrolled(side)
        }
    }
}
