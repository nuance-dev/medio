import AppKit
import XCTest
@testable import Medio

final class EditorTests: XCTestCase {
    @MainActor
    func testSwapAndNavigationStayWithinTheirWindow() throws {
        let session = ComparisonSession()
        let otherSession = ComparisonSession()
        let original = CustomTextView()
        let revised = CustomTextView()
        let other = CustomTextView()
        session.attach(original, side: .left)
        session.attach(revised, side: .right)
        otherSession.attach(other, side: .left)
        original.string = "First 🍎"
        revised.string = "Last"
        other.string = "Untouched"
        session.swap()
        XCTAssertEqual(original.string, "Last")
        XCTAssertEqual(revised.string, "First 🍎")
        XCTAssertEqual(other.string, "Untouched")
        XCTAssertNil(otherSession.current)
    }

    @MainActor
    func testLatestEditWinsAndJumpPreservesSelection() async throws {
        let session = ComparisonSession()
        let original = CustomTextView(frame: NSRect(x: 0, y: 0, width: 320, height: 120))
        let revised = CustomTextView(frame: original.frame)
        session.attach(original, side: .left)
        session.attach(revised, side: .right)
        original.string = "old"
        session.edited()
        original.string = "A🍎\nsame\nB"
        revised.string = "A🍋\nsame\nC"
        session.edited()
        original.setSelectedRange(NSRange(location: 1, length: 2))
        for _ in 0..<100 {
            if !session.isUpdating { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(session.comparison.changes.count, 2)
        session.step(forward: false)
        XCTAssertEqual(session.current, 1)
        XCTAssertEqual(original.selectedRange(), NSRange(location: 1, length: 2))
        XCTAssertEqual(original.string, "A🍎\nsame\nB")
    }
}
