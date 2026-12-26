import XCTest

final class AppRelauncherTests: XCTestCase {

    @MainActor
    func test_terminatesOnlyAfterLaunchCompletes() async throws {
        var events: [String] = []
        let sut = AppRelauncher(
            launch: {
                events.append("launch started")
                await Task.yield()
                events.append("launch finished")
            },
            terminate: { events.append("terminate") }
        )
        try await sut.relaunch()
        XCTAssertEqual(events, ["launch started", "launch finished", "terminate"])
    }

    @MainActor
    func test_keepsRunningWhenLaunchFails() async {
        var terminated = false
        let sut = AppRelauncher(
            launch: { throw CocoaError(.fileNoSuchFile) },
            terminate: { terminated = true }
        )
        do {
            try await sut.relaunch()
            XCTFail("Expected launch error")
        } catch {}
        XCTAssertFalse(terminated)
    }
}
