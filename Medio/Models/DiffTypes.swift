import Foundation

public struct Line {
    public let text: String
    public let range: NSRange
    
    public init(text: String, range: NSRange) {
        self.text = text
        self.range = range
    }
}

public enum DiffType: Hashable {
    case addition, deletion, modification
}

public struct WordDiff: Hashable {
    public let range: NSRange
    public let type: DiffType
    
    public init(range: NSRange, type: DiffType) {
        self.range = range
        self.type = type
    }
}

public enum DiffSide: Hashable {
    case left, right
}

public struct LineDiff: Hashable {
    public let range: NSRange
    public let wordDiffs: [WordDiff]
    public let isDifferent: Bool
    public let lineNumber: Int
    
    public init(range: NSRange, wordDiffs: [WordDiff], isDifferent: Bool, lineNumber: Int) {
        self.range = range
        self.wordDiffs = wordDiffs
        self.isDifferent = isDifferent
        self.lineNumber = lineNumber
    }
}

/// Document overview positions share a scale across both sets of logical lines.
/// The mark is capped so a one-line comparison doesn't paint the entire divider.
struct ChangeMarker {
    let change: Change
    let top: CGFloat
    let height: CGFloat

    func distance(to y: CGFloat) -> CGFloat {
        max(0, top - y, y - top - height)
    }
}

extension Comparison {
    func markers(height: CGFloat) -> [ChangeMarker] {
        let scale = max(0, height - 12) / CGFloat(max(1, original.count + revised.count))
        return changes.map { change in
            let position = change.original.lowerBound + change.revised.lowerBound
            let length = change.original.count + change.revised.count
            return ChangeMarker(change: change, top: 4 + CGFloat(position) * scale,
                                height: min(24, max(4, CGFloat(length) * scale)))
        }
    }
}
