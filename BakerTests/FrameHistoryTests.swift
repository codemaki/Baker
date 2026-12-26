import XCTest

final class FrameHistoryTests: XCTestCase {

    private let original = CGRect(x: 100, y: 100, width: 600, height: 400)
    private let left = CGRect(x: 0, y: 25, width: 720, height: 875)
    private let right = CGRect(x: 720, y: 25, width: 720, height: 875)

    func test_consecutiveMovesKeepOriginalFrame() {
        var sut = FrameHistory<String>()
        sut.willMove("w", from: original)
        sut.didMove("w", to: [left])
        sut.willMove("w", from: left)
        sut.didMove("w", to: [right])
        XCTAssertEqual(sut.takeOriginal(for: "w"), original)
        XCTAssertNil(sut.takeOriginal(for: "w"))
    }

    func test_manualMoveBecomesNewOriginal() {
        var sut = FrameHistory<String>()
        let manual = CGRect(x: 300, y: 200, width: 500, height: 500)
        sut.willMove("w", from: original)
        sut.didMove("w", to: [left])
        sut.willMove("w", from: manual)
        sut.didMove("w", to: [right])
        XCTAssertEqual(sut.takeOriginal(for: "w"), manual)
    }

    func test_clampedFrameStillCountsAsOurs() {
        var sut = FrameHistory<String>()
        let clamped = CGRect(x: 0, y: 25, width: 900, height: 875)
        sut.willMove("w", from: original)
        sut.didMove("w", to: [left, clamped])
        sut.willMove("w", from: clamped)
        XCTAssertEqual(sut.takeOriginal(for: "w"), original)
    }

    func test_dropsLeastRecentlyUsedWindowsBeyondLimit() {
        var sut = FrameHistory<Int>(limit: 2)
        sut.willMove(1, from: original)
        sut.willMove(2, from: original)
        sut.willMove(1, from: original)
        sut.willMove(3, from: original)
        XCTAssertEqual(sut.count, 2)
        XCTAssertNil(sut.takeOriginal(for: 2))
        XCTAssertEqual(sut.takeOriginal(for: 1), original)
    }
}
