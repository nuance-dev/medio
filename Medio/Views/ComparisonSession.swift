import Accessibility
import AppKit
import SwiftUI

/// The two editors, their undo history and their navigation belong to one window.
@MainActor
final class ComparisonSession: ObservableObject {
    @Published private(set) var comparison = Comparison(original: [], revised: [], changes: [])
    @Published private(set) var isUpdating = false
    @Published private(set) var current: Int?
    @Published private(set) var focused: DiffSide?
    @Published var linked = false

    private weak var original: CustomTextView?
    private weak var revised: CustomTextView?
    private let worker = DispatchQueue(label: "Medio.comparison", qos: .userInitiated)
    private var pending: DispatchWorkItem?
    private var revision = 0
    private var scrolling = false

    func editor(_ side: DiffSide) -> CustomTextView? {
        side == .left ? original : revised
    }

    func attach(_ view: CustomTextView, side: DiffSide) {
        if side == .left {
            original = view
            DispatchQueue.main.async { [weak self, weak view] in
                guard self?.focused == nil, view?.window != nil else { return }
                self?.focus(.left)
            }
        } else {
            revised = view
        }
    }

    func focus(_ side: DiffSide) {
        guard let view = editor(side) else { return }
        view.window?.makeFirstResponder(view)
    }

    func didFocus(_ side: DiffSide) {
        if focused != side { focused = side }
    }

    func edited() {
        pending?.cancel()
        revision += 1
        current = nil
        isUpdating = true
        let left = original?.string ?? ""
        let right = revised?.string ?? ""
        let work = DispatchWorkItem { [weak self, revision] in
            let result = DiffAnalyzer(sourceText: left, targetText: right).compare()
            DispatchQueue.main.async {
                guard let self, self.revision == revision else { return }
                self.pending = nil
                self.comparison = result
                self.isUpdating = false
            }
        }
        pending = work
        worker.asyncAfter(deadline: .now() + .milliseconds(60), execute: work)
    }

    func step(forward: Bool) {
        guard !isUpdating, let index = comparison.destination(from: current, forward: forward) else { return }
        go(to: index)
    }

    func go(to index: Int) {
        guard !isUpdating, comparison.changes.indices.contains(index) else { return }
        current = index
        let change = comparison.changes[index]
        scrolling = true
        defer { scrolling = false }
        for side in [DiffSide.left, .right] {
            guard let view = editor(side) else { continue }
            let lines = comparison.lines(on: side)
            let line = change.lines(on: side).lowerBound
            let location = line < lines.count ? lines[line].range.location : view.string.utf16.count
            view.reveal(location)
        }
        let message = "Change \(index + 1) of \(comparison.changes.count). \(change.description)"
        AccessibilityNotification.Announcement(message).post()
    }

    // Linked scrolling is proportional so different wrapping and document
    // lengths still allow both ends of each document to be reached.
    func scrolled(_ side: DiffSide) {
        guard linked, !scrolling,
              let source = editor(side), let target = editor(side == .left ? .right : .left),
              let clip = target.enclosingScrollView?.contentView else { return }
        let height = source.bounds.height - source.visibleRect.height
        let otherHeight = target.bounds.height - clip.bounds.height
        guard height > 0, otherHeight > 0 else { return }
        let progress = min(1, max(0, source.visibleRect.minY / height))
        let y = round(progress * otherHeight)
        guard abs(clip.bounds.minY - y) >= 1 else { return }
        scrolling = true
        clip.scroll(to: NSPoint(x: 0, y: y))
        target.enclosingScrollView?.reflectScrolledClipView(clip)
        scrolling = false
    }

    func paste(_ side: DiffSide) {
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            NSSound.beep()
            return
        }
        focus(side)
        editor(side)?.replaceAll(with: text)
    }

    func copy(_ side: DiffSide) {
        guard let text = editor(side)?.string, !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func swap() {
        guard let original, let revised else { return }
        let left = original.string
        let right = revised.string
        guard !left.utf8.elementsEqual(right.utf8) else { return }
        let undo = original.undoManager
        undo?.beginUndoGrouping()
        original.replaceAll(with: right)
        revised.replaceAll(with: left)
        undo?.setActionName("Swap Sides")
        undo?.endUndoGrouping()
    }
}
