import XCTest
import CoreGraphics

final class CaptureCoordinatorTests: XCTestCase {
    @MainActor
    func test_duplicateStartsAreIgnoredDuringCaptureAndCancellationAllowsRestart() async {
        let capture = CaptureStub()
        var calls = 0
        var pending: CheckedContinuation<CGImage?, Never>?
        capture.handler = {
            calls += 1
            return await withCheckedContinuation { pending = $0 }
        }
        let sut = makeCoordinator(capture: capture)
        sut.start()
        sut.start()
        await waitUntil { pending != nil }
        sut.start()
        XCTAssertEqual(calls, 1)
        pending?.resume(returning: nil)
        pending = nil
        await waitUntil { !sut.isRunning }

        sut.start()
        await waitUntil { pending != nil }
        XCTAssertEqual(calls, 2)
        pending?.resume(returning: nil)
        await waitUntil { !sut.isRunning }
    }

    @MainActor
    func test_remainsBusyThroughOCRAndNotification() async {
        let capture = CaptureStub()
        let ocr = OCRStub()
        let notification = NotificationStub()
        var captureCalls = 0
        var pendingOCR: CheckedContinuation<String, Never>?
        var pendingNotification: CheckedContinuation<Void, Never>?
        capture.handler = {
            captureCalls += 1
            return Self.image()
        }
        ocr.handler = {
            await withCheckedContinuation { pendingOCR = $0 }
        }
        notification.handler = {
            await withCheckedContinuation { pendingNotification = $0 }
        }
        let sut = makeCoordinator(capture: capture, ocr: ocr, notification: notification)
        sut.start()
        await waitUntil { pendingOCR != nil }
        sut.start()
        XCTAssertTrue(sut.isRunning)
        XCTAssertEqual(captureCalls, 1)

        // No match produces a notification without opening a browser or changing the clipboard.
        pendingOCR?.resume(returning: "no issue key")
        await waitUntil { pendingNotification != nil }
        sut.start()
        XCTAssertTrue(sut.isRunning)
        XCTAssertEqual(captureCalls, 1)
        pendingNotification?.resume()
        await waitUntil { !sut.isRunning }

        capture.handler = { captureCalls += 1; return nil }
        sut.start()
        await waitUntil { !sut.isRunning }
        XCTAssertEqual(captureCalls, 2)
    }

    @MainActor
    func test_captureErrorAllowsRestartAfterErrorNotification() async {
        let capture = CaptureStub()
        let notification = NotificationStub()
        var notifications = 0
        capture.handler = { throw TestError.failed }
        notification.handler = { notifications += 1 }
        let sut = makeCoordinator(capture: capture, notification: notification)
        for expected in 1...2 {
            sut.start()
            await waitUntil { !sut.isRunning }
            XCTAssertEqual(notifications, expected)
        }
    }

    @MainActor
    func test_missingPermissionDoesNotCaptureOrLeaveBusyState() async {
        let permissions = PermissionsStub()
        permissions.hasScreenCapturePermission = false
        let capture = CaptureStub()
        var calls = 0
        var prompts = 0
        capture.handler = { calls += 1; return nil }
        let sut = makeCoordinator(capture: capture, permissions: permissions, onPermissionMissing: { prompts += 1 })
        sut.start()
        XCTAssertEqual(prompts, 1)
        XCTAssertEqual(calls, 0)
        XCTAssertFalse(sut.isRunning)
        permissions.hasScreenCapturePermission = true
        sut.start()
        await waitUntil { !sut.isRunning }
        XCTAssertEqual(calls, 1)
    }

    @MainActor
    func test_missingBaseURLPromptsWithoutCapturing() async {
        let capture = CaptureStub()
        var calls = 0
        var prompts = 0
        capture.handler = { calls += 1; return nil }
        let sut = makeCoordinator(
            capture: capture, settings: SettingsStub(baseURL: ""), onBaseURLMissing: { prompts += 1 }
        )
        sut.start()
        XCTAssertFalse(sut.isRunning)
        XCTAssertEqual(prompts, 1)
        XCTAssertEqual(calls, 0)
    }

    @MainActor
    func test_configuredProjectKeysFilterMatches() async {
        let capture = CaptureStub()
        let ocr = OCRStub()
        let notification = NotificationStub()
        capture.handler = { Self.image() }
        ocr.handler = { "ABC-1" }
        // 허용 목록에 없는 키뿐이므로 브라우저를 열지 않고 "찾지 못함" 알림만 보낸다.
        let sut = makeCoordinator(
            capture: capture, ocr: ocr, notification: notification,
            settings: SettingsStub(projectKeys: ["PROJ"])
        )
        sut.start()
        await waitUntil { !sut.isRunning }
        XCTAssertEqual(notification.bodies, ["이슈 키를 찾지 못했습니다"])
    }

    @MainActor
    func test_errorNotificationIsReadable() async {
        let capture = CaptureStub()
        let notification = NotificationStub()
        capture.handler = { throw ScreenCaptureError.noDisplayFound }
        let sut = makeCoordinator(capture: capture, notification: notification)
        sut.start()
        await waitUntil { !sut.isRunning }
        XCTAssertEqual(notification.bodies, ["오류가 발생했습니다: 캡처할 디스플레이를 찾지 못했습니다."])
    }

    @MainActor
    func test_ocrLogOmitsRecognizedText() {
        let message = CaptureCoordinator.ocrLogMessage(for: "secret PROJ-1")
        XCTAssertFalse(message.contains("secret"))
        XCTAssertFalse(message.contains("PROJ-1"))
        XCTAssertTrue(message.contains("13"))
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        let deadline = Date().addingTimeInterval(2)
        while !condition(), Date() < deadline {
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTAssertTrue(condition(), "Timed out waiting for capture state", file: file, line: line)
    }

    @MainActor
    private func makeCoordinator(
        capture: CaptureStub,
        ocr: OCRStub = OCRStub(),
        notification: NotificationStub = NotificationStub(),
        permissions: PermissionsStub = PermissionsStub(),
        settings: SettingsStub = SettingsStub(),
        onBaseURLMissing: @escaping @MainActor () -> Void = {},
        onPermissionMissing: @escaping @MainActor () -> Void = {}
    ) -> CaptureCoordinator {
        CaptureCoordinator(
            captureService: capture, ocrService: ocr,
            issueKeyExtractor: IssueKeyExtractor(), urlBuilder: URLBuilder(),
            notificationService: notification, settings: settings,
            permissionsService: permissions, onPermissionMissing: onPermissionMissing,
            onBaseURLMissing: onBaseURLMissing
        )
    }

    private static func image() -> CGImage {
        CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 8,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
    }
}

private enum TestError: Error { case failed }

private final class CaptureStub: ScreenCaptureServicing {
    var handler: @MainActor () async throws -> CGImage? = { nil }
    func captureInteractive() async throws -> CGImage? { try await handler() }
}

private final class OCRStub: TextRecognitionServicing {
    var handler: @MainActor () async throws -> String = { "" }
    func recognize(image: CGImage, languages: [String]) async throws -> String { try await handler() }
}

private final class NotificationStub: NotificationServicing {
    var handler: @MainActor () async -> Void = {}
    func requestAuthorization() async {}
    private(set) var bodies: [String] = []
    func notify(title: String, body: String) async {
        bodies.append(body)
        await handler()
    }
}

private final class PermissionsStub: PermissionsServicing {
    var hasScreenCapturePermission = true
    func requestScreenCapturePermission() -> Bool { hasScreenCapturePermission }
    func openSystemSettings() {}
}

private struct SettingsStub: AppSettingsReading {
    var baseURL = "https://example.com/browse/"
    var projectKeys: Set<String> = []
    let ocrLanguages = ["en-US"]
    let postCaptureAction = PostCaptureAction.openURL
    let showMultiMatchPicker = false
}
