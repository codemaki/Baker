import AppKit

// MARK: - 앱 재시작
/// 새 인스턴스 실행이 확인된 뒤에만 현재 앱을 종료한다.
///
/// `open`은 이미 실행 중인 앱을 활성화하기만 하므로, 호출 직후 종료하면 앱이 다시 뜨지 않는다.
@MainActor
final class AppRelauncher {

    typealias Launch = @MainActor () async throws -> Void

    private let launch: Launch
    private let terminate: @MainActor () -> Void

    init(
        launch: @escaping Launch = AppRelauncher.launchNewInstance,
        terminate: @escaping @MainActor () -> Void = { NSApplication.shared.terminate(nil) }
    ) {
        self.launch = launch
        self.terminate = terminate
    }

    /// - Throws: 새 인스턴스 실행 실패. 이때 현재 앱은 종료하지 않는다.
    func relaunch() async throws {
        try await launch()
        terminate()
    }

    private static func launchNewInstance() async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        _ = try await NSWorkspace.shared.openApplication(
            at: Bundle.main.bundleURL,
            configuration: configuration
        )
    }
}
