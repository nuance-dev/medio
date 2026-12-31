import Foundation
import Differ

/// Ranges use zero-based logical lines. An empty range points to the insertion
/// position on the side that has no text for this change.
struct Change: Equatable {
    let original: Range<Int>
    let revised: Range<Int>

    func lines(on side: DiffSide) -> Range<Int> {
        side == .left ? original : revised
    }

    var description: String {
        func label(_ range: Range<Int>) -> String {
            range.count == 1 ? "line \(range.lowerBound + 1)" : "lines \(range.lowerBound + 1)–\(range.upperBound)"
        }
        if original.isEmpty { return "Added \(label(revised))" }
        if revised.isEmpty { return "Removed \(label(original))" }
        return "Changed \(label(original))"
    }
}

struct Comparison {
    let original: [LineDiff]
    let revised: [LineDiff]
    let changes: [Change]

    func lines(on side: DiffSide) -> [LineDiff] {
        side == .left ? original : revised
    }

    func destination(from current: Int?, forward: Bool) -> Int? {
        guard !changes.isEmpty else { return nil }
        guard let current else { return forward ? 0 : changes.count - 1 }
        return (current + (forward ? 1 : -1) + changes.count) % changes.count
    }
}

struct DiffAnalyzer {
    let sourceText: String
    let targetText: String

    func computeDifferences() -> [LineDiff] { compare().original }

    func compare() -> Comparison {
        let left = Self.lines(sourceText)
        let right = Self.lines(targetText)
        let changes = Self.changes(left, right)
        var original = Self.unchanged(left)
        var revised = Self.unchanged(right)

        for change in changes {
            let a = change.original
            let b = change.revised
            for offset in 0..<max(a.count, b.count) {
                let i = a.lowerBound + offset
                let j = b.lowerBound + offset
                if i >= a.upperBound {
                    revised[j] = Self.mark(right[j], at: j, type: .addition)
                } else if j >= b.upperBound {
                    original[i] = Self.mark(left[i], at: i, type: .deletion)
                } else {
                    let lhs = Self.tokens(left[i])
                    let rhs = Self.tokens(right[j])
                    let edits = Self.changes(lhs, rhs)
                    original[i] = Self.mark(left[i], at: i, tokens: lhs, edits: edits.map(\.original))
                    revised[j] = Self.mark(right[j], at: j, tokens: rhs, edits: edits.map(\.revised))
                }
            }
        }
        return Comparison(original: original, revised: revised, changes: changes)
    }

    // Treat CRLF as one logical break while retaining both UTF-16 units in
    // AppKit offsets. A final newline creates a navigable empty last line.
    private static func lines(_ text: String) -> [Line] {
        guard !text.isEmpty else { return [] }
        var offset = 0
        return text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { slice in
            let range = NSRange(location: offset, length: slice.utf16.count)
            offset = NSMaxRange(range)
            if slice.endIndex < text.endIndex { offset += text[slice.endIndex].utf16.count }
            return Line(text: String(slice), range: range)
        }
    }

    // Keep extended grapheme clusters intact. Compare text in sequence, including
    // repeated identifiers, punctuation, case and whitespace.
    private static func tokens(_ line: Line) -> [Line] {
        var result: [Line] = []
        var offset = line.range.location
        var word = ""
        func emit(_ value: String) {
            let range = NSRange(location: offset, length: value.utf16.count)
            result.append(Line(text: value, range: range))
            offset = NSMaxRange(range)
        }
        for character in line.text {
            if character.isLetter || character.isNumber || character == "_" {
                word.append(character)
            } else {
                if !word.isEmpty { emit(word); word = "" }
                emit(String(character))
            }
        }
        if !word.isEmpty { emit(word) }
        return result
    }

    private static func unchanged(_ lines: [Line]) -> [LineDiff] {
        lines.enumerated().map { index, line in
            LineDiff(range: line.range, wordDiffs: [], isDifferent: false, lineNumber: index)
        }
    }

    private static func mark(_ line: Line, at index: Int, type: DiffType) -> LineDiff {
        let word = WordDiff(range: line.range, type: type)
        return LineDiff(range: line.range, wordDiffs: [word], isDifferent: true, lineNumber: index)
    }

    private static func mark(_ line: Line, at index: Int, tokens: [Line], edits: [Range<Int>]) -> LineDiff {
        let words = edits.compactMap { edit -> WordDiff? in
            guard let first = edit.first, let last = edit.last else { return nil }
            let range = NSUnionRange(tokens[first].range, tokens[last].range)
            return WordDiff(range: range, type: .modification)
        }
        return LineDiff(range: line.range, wordDiffs: words, isDifferent: true, lineNumber: index)
    }

    private static func changes(_ left: [Line], _ right: [Line]) -> [Change] {
        var result: [Change] = []

        func align(_ lhs: ArraySlice<Line>, _ rhs: ArraySlice<Line>, depth: Int) {
            var a = lhs
            var b = rhs
            while let x = a.first, let y = b.first, x.text == y.text {
                a.removeFirst()
                b.removeFirst()
            }
            while let x = a.last, let y = b.last, x.text == y.text {
                a.removeLast()
                b.removeLast()
            }
            if a.isEmpty && b.isEmpty { return }
            if a.isEmpty || b.isEmpty {
                result.append(Change(original: a.indices, revised: b.indices))
                return
            }

            // Differ retains its Myers search traces. Bound peak memory on
            // unrelated large pastes by partitioning at shared text first.
            if a.count + b.count > 512 {
                if depth < 24, let (i, j) = pivot(a, b) {
                    align(a[..<i], b[..<j], depth: depth + 1)
                    align(a[(i + 1)...], b[(j + 1)...], depth: depth + 1)
                } else {
                    result.append(Change(original: a.indices, revised: b.indices))
                }
                return
            }

            let diff = Array(a).diff(Array(b), isEqual: { $0.text == $1.text })
            var removed = Set<Int>()
            var added = Set<Int>()
            for operation in diff {
                switch operation {
                case .delete(let index): removed.insert(a.startIndex + index)
                case .insert(let index): added.insert(b.startIndex + index)
                }
            }
            var i = a.startIndex
            var j = b.startIndex
            while i < a.endIndex || j < b.endIndex {
                let start = (i, j)
                while removed.contains(i) { i += 1 }
                while added.contains(j) { j += 1 }
                if start != (i, j) {
                    result.append(Change(original: start.0..<i, revised: start.1..<j))
                }
                // Advance over the next matching pair.
                i += 1
                j += 1
            }
        }

        align(left[...], right[...], depth: 0)
        return result
    }

    private static func pivot(_ a: ArraySlice<Line>, _ b: ArraySlice<Line>) -> (Int, Int)? {
        let middleA = a.startIndex + a.count / 2
        let middleB = b.startIndex + b.count / 2
        var positions: [String: Int] = [:]
        for j in b.indices {
            if let old = positions[b[j].text], abs(old - middleB) <= abs(j - middleB) { continue }
            positions[b[j].text] = j
        }
        var best: (Int, Int)?
        var distance = Int.max
        for i in a.indices {
            guard let j = positions[a[i].text] else { continue }
            let score = abs(i - middleA) + abs(j - middleB)
            if score < distance {
                distance = score
                best = (i, j)
            }
        }
        return best
    }
}
