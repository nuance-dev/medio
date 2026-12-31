import AppKit

final class CustomTextView: NSTextView {
    var onFocus: (() -> Void)?

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        onFocus?()
        return true
    }

    func replaceAll(with text: String) {
        breakUndoCoalescing()
        insertText(text, replacementRange: NSRange(location: 0, length: string.utf16.count))
        breakUndoCoalescing()
        setSelectedRange(NSRange(location: 0, length: 0))
        scrollRangeToVisible(selectedRange())
    }

    /// Move the viewport without changing the user's insertion point or selection.
    func reveal(_ location: Int) {
        guard let manager = layoutManager, let container = textContainer else { return }
        guard location < string.utf16.count else {
            scrollRangeToVisible(NSRange(location: string.utf16.count, length: 0))
            return
        }
        let range = NSRange(location: location, length: 1)
        manager.ensureLayout(forCharacterRange: range)
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let rect = manager.boundingRect(forGlyphRange: glyphs, in: container)
        scroll(NSPoint(x: 0, y: max(0, rect.minY + textContainerOrigin.y - visibleRect.height / 3)))
    }
}
