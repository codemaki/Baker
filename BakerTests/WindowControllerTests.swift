import XCTest

final class WindowControllerTests: XCTestCase {
    func test_restorePreservesSavedAXFrameOnPrimaryAndSecondaryDisplays() {
        for saved in [
            CGRect(x: 100, y: 100, width: 600, height: 400),
            CGRect(x: -1400, y: -800, width: 800, height: 600)
        ] {
            XCTAssertEqual(WindowController.targetFrame(
                for: .restore,
                screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                previousAXFrame: saved,
                primaryScreenHeight: 900
            ), saved)
        }
    }

    func test_topHalfConvertsVisibleScreenCoordinatesToAX() {
        XCTAssertEqual(WindowController.targetFrame(
            for: .topHalf,
            screenFrame: CGRect(x: 1440, y: 100, width: 1200, height: 800),
            previousAXFrame: nil,
            primaryScreenHeight: 1000
        ), CGRect(x: 1440, y: 100, width: 1200, height: 400))
    }

    func test_restoreWithoutHistoryCentersAtSeventyPercent() {
        XCTAssertEqual(WindowController.targetFrame(
            for: .restore,
            screenFrame: CGRect(x: 0, y: 0, width: 1000, height: 800),
            previousAXFrame: nil,
            primaryScreenHeight: 900
        ), CGRect(x: 150, y: 220, width: 700, height: 560))
    }
}
