import AppKit

/// Draw only visible logical lines. Wrapped fragments don't get another number.
final class LineNumberView: NSView {
    weak var editor: NSTextView?
    var side: DiffSide = .left
    var lines: [LineDiff] = []
    var active: Range<Int>?
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let editor, let layout = editor.layoutManager,
              let container = editor.textContainer, !lines.isEmpty else { return }

        let origin = editor.textContainerOrigin
        let rect = editor.visibleRect.offsetBy(dx: -origin.x, dy: -origin.y)
        let glyphs = layout.glyphRange(forBoundingRect: rect, in: container)
        let visible = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        var low = 0
        var high = lines.count
        while low < high {
            let mid = (low + high) / 2
            if NSMaxRange(lines[mid].range) < visible.location {
                low = mid + 1
            } else {
                high = mid
            }
        }

        let length = editor.string.utf16.count
        let color: NSColor = side == .left ? .systemRed : .systemGreen
        for line in lines.dropFirst(low) {
            let location = line.range.location
            guard location <= NSMaxRange(visible), location <= length else { break }
            let fragment: NSRect
            if location == length {
                fragment = layout.extraLineFragmentRect
            } else {
                let glyph = layout.glyphIndexForCharacter(at: location)
                fragment = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            }
            let y = fragment.minY - rect.minY
            let selected = active?.contains(line.lineNumber) == true
            let number = "\(line.lineNumber + 1)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: selected ? .bold : .regular),
                .foregroundColor: selected ? NSColor.labelColor : NSColor.secondaryLabelColor
            ]
            let size = number.size(withAttributes: attributes)
            number.draw(at: NSPoint(x: 39 - size.width, y: y + (fragment.height - size.height) / 2),
                        withAttributes: attributes)
            if line.isDifferent {
                let symbol: NSString = side == .left ? "−" : "+"
                symbol.draw(at: NSPoint(x: 45, y: y), withAttributes: [
                    .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold),
                    .foregroundColor: color
                ])
            }
            if selected {
                color.setFill()
                NSRect(x: 4, y: y, width: 3, height: fragment.height).fill()
            }
        }
    }
}
