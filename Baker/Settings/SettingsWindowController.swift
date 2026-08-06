import AppKit
import SwiftUI

// MARK: - 설정 윈도우 컨트롤러
/// `SettingsRootView`를 `NSHostingController` + `NSWindow`로 띄우는 헬퍼.
/// (PermissionsWindowController와 동일 패턴 — AppKit 앱에서 SwiftUI 화면을 재사용 가능한 윈도우로 노출.)
@MainActor
final class SettingsWindowController {

    private let loginItemService: LoginItemServicing
    private let permissionsService: PermissionsServicing
    private var window: NSWindow?

    init(loginItemService: LoginItemServicing, permissionsService: PermissionsServicing) {
        self.loginItemService = loginItemService
        self.permissionsService = permissionsService
    }

    /// 윈도우를 표시한다 (이미 떠 있으면 활성화만).
    func show() {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let view = SettingsRootView(
            loginItemService: loginItemService,
            permissionsService: permissionsService
        )

        let hosting = NSHostingController(rootView: view)
        let win = NSWindow(contentViewController: hosting)
        win.title = "Baker 설정"
        win.styleMask = [.titled, .closable]
        // 닫아도 컨트롤러가 다시 show()하면 재사용할 수 있도록 release 방지.
        win.isReleasedWhenClosed = false
        win.center()
        win.makeKeyAndOrderFront(nil)
        // LSUIElement 앱은 자동 활성화되지 않으므로 명시적 활성화 필요.
        NSApp.activate(ignoringOtherApps: true)

        window = win
    }
}
