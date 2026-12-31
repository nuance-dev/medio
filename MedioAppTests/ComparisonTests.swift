import XCTest
@testable import Medio

final class ComparisonTests: XCTestCase {
    private func compare(_ original: String, _ revised: String) -> Comparison {
        DiffAnalyzer(sourceText: original, targetText: revised).compare()
    }

    private func highlights(_ lines: [LineDiff], in text: String) -> [String] {
        lines.flatMap(\.wordDiffs).map {
            XCTAssertNotNil(Range($0.range, in: text))
            return (text as NSString).substring(with: $0.range)
        }
    }

    func testReportedWordReplacement() {
        let a = "I have a lot other experience"
        let b = "I have a lot other work"
        let result = compare(a, b)
        XCTAssertEqual(highlights(result.original, in: a), ["experience"])
        XCTAssertEqual(highlights(result.revised, in: b), ["work"])
    }

    func testSingleComparisonAlignsInsertDeleteAndReplace() {
        let diff = compare("A\nB\nC\nD\nE\nF", "A\nx\nB\nC\nd\nE")
        XCTAssertEqual(diff.changes, [
            Change(original: 1..<1, revised: 1..<2),
            Change(original: 3..<4, revised: 4..<5),
            Change(original: 5..<6, revised: 6..<6)
        ])
        XCTAssertEqual(diff.original.filter(\.isDifferent).map(\.lineNumber), [3, 5])
        XCTAssertEqual(diff.revised.filter(\.isDifferent).map(\.lineNumber), [1, 4])
        XCTAssertEqual(diff.revised[1].wordDiffs.first?.type, .addition)
        XCTAssertEqual(diff.original[5].wordDiffs.first?.type, .deletion)
    }

    func testCaseSpacingPunctuationAndRepeatedTokens() {
        for (a, b) in [("a a b", "a b"), ("a b", "b a"), ("let x = 1", "let X = 1"),
                       ("a b", "a  b"), ("foo()", "foo[]"), ("A\nB", "B\nA")] {
            let result = compare(a, b)
            XCTAssertFalse(result.changes.isEmpty)
            XCTAssertFalse(highlights(result.original, in: a).isEmpty && highlights(result.revised, in: b).isEmpty)
        }
    }

    func testUnicodeRangesAfterCRLFAndEmoji() {
        let a = "A\r\n🧑🏽‍💻 café 🔆"
        let b = "A\n🧑🏽‍💻 café 🌙"
        let result = compare(a, b)
        XCTAssertEqual(result.original.count, 2)
        XCTAssertEqual(result.original[1].range.location, 3)
        XCTAssertEqual(result.revised[1].range.location, 2)
        XCTAssertEqual(highlights(result.original, in: a), ["🔆"])
        XCTAssertEqual(highlights(result.revised, in: b), ["🌙"])
        XCTAssertTrue(compare("A\r\nB", "A\nB").changes.isEmpty)
        XCTAssertEqual(compare("A", "A\n").changes, [Change(original: 1..<1, revised: 1..<2)])
    }

    func testEmptyAndOneSided() {
        XCTAssertTrue(compare("", "").changes.isEmpty)
        XCTAssertEqual(compare("", "a\nb").changes, [Change(original: 0..<0, revised: 0..<2)])
        XCTAssertEqual(compare("a\n\nb", "").changes, [Change(original: 0..<3, revised: 0..<0)])
        XCTAssertTrue(compare("a\n\nb", "a\n\nb").changes.isEmpty)
    }

    func testNavigationWrapsFromEitherEnd() {
        let result = compare("a\nkeep\nb", "c\nkeep\nd")
        XCTAssertEqual(result.destination(from: nil, forward: true), 0)
        XCTAssertEqual(result.destination(from: nil, forward: false), 1)
        XCTAssertEqual(result.destination(from: 1, forward: true), 0)
        XCTAssertEqual(result.destination(from: 0, forward: false), 1)
        XCTAssertNil(compare("a", "a").destination(from: nil, forward: true))
    }

    func testMapTracksBothSidesAndHasRoomForTheSelection() {
        let comparison = compare("one\ntwo\nthree", "one\nnew\ntwo\nlast")
        let markers = comparison.markers(height: 280)
        XCTAssertEqual(markers.map(\.change), comparison.changes)
        XCTAssertEqual(markers.count, 2)
        XCTAssertEqual(markers.first?.distance(to: 90), 0)
        XCTAssertGreaterThan(markers.last!.distance(to: 90), 0)
        for marker in markers {
            XCTAssertGreaterThanOrEqual(marker.top, 2)
            XCTAssertLessThanOrEqual(marker.top + marker.height, 278)
        }
        XCTAssertTrue(compare("same", "same").markers(height: 280).isEmpty)
    }

    func testLargePasteWithDistantChanges() {
        let a = (0..<5000).map { "item \($0)" }
        var b = a
        b[0] = "first"
        b[4999] = "last"
        b.insert("new", at: 1900)
        let result = compare(a.joined(separator: "\n"), b.joined(separator: "\n"))
        XCTAssertEqual(result.changes, [
            Change(original: 0..<1, revised: 0..<1),
            Change(original: 1900..<1900, revised: 1900..<1901),
            Change(original: 4999..<5000, revised: 5000..<5001)
        ])
    }

    func testEveryEditScriptReconstructsTheRevisionIncludingDuplicates() {
        let samples = (1..<32).map { number in
            String(number, radix: 2).dropFirst().map { String($0) }
        }
        for original in samples {
            for revised in samples {
                let result = compare(original.joined(separator: "\n"), revised.joined(separator: "\n"))
                var restored = original
                for change in result.changes.reversed() {
                    restored.replaceSubrange(change.original, with: revised[change.revised])
                }
                XCTAssertEqual(restored, revised)
            }
        }
    }
}
