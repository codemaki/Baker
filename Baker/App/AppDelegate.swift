import Cocoa
import ApplicationServices
import Carbon

// @MainActor: AppKit 콜백/타이머 등 모든 사용이 이미 메인 스레드 — 새 기능(@MainActor 서비스) 호출을 위해 명시.
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem?
    private let windowController = WindowController()
    private var permissionCheckTimer: Timer?
    private var hasAccessibilityPermission = false
    private let loginItemService: LoginItemServicing = LoginItemService()

    private var bonfireFrames: [NSImage] = []
    private var bonfireFrameIndex = 0
    private var bonfireAnimationTimer: Timer?
    private var areScreensAsleep = false

    // MARK: Jira 캡처 기능 (Features/JiraCapture)
    private var captureCoordinator: CaptureCoordinator?
    private var captureHotkeyManager: CaptureHotkeyManaging?
    private var permissionsWindowController: PermissionsWindowController?
    private var settingsWindowController: SettingsWindowController?

    // 메뉴를 열 때마다 시스템 상태와 동기화하기 위한 참조 (설정 탭에서도 변경 가능).
    private var autoLaunchMenuItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        hasAccessibilityPermission = AXIsProcessTrusted()

        setupJiraCapture()
        setupMenuBar()
        registerHotkeys()

        // Start monitoring permission status
        startPermissionMonitoring()

        // 안내창은 모달이므로 메뉴바와 단축키를 모두 준비한 뒤에 띄운다.
        if !hasAccessibilityPermission {
            RunLoop.main.perform { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, !self.promptForAccessibilityPermission() else { return }
                    self.showAccessibilityAlert()
                }
            }
        }

        print("Baker app started")
    }

    // MARK: - Jira 캡처 기능 조립
    /// 캡처 → OCR → 이슈 키 추출 → URL 열기 플로우의 의존성 그래프를 조립한다.
    /// (JiraJump 앱 진입점에서 이식 — 싱글톤 대신 명시적 주입.)
    private func setupJiraCapture() {
        let notificationService = NotificationService()
        let settings = AppSettings()
        let permissionsService = PermissionsService()
        let permissionsWindowController = PermissionsWindowController(service: permissionsService)
        self.permissionsWindowController = permissionsWindowController

        self.settingsWindowController = SettingsWindowController(
            loginItemService: loginItemService,
            permissionsService: permissionsService
        )

        let coordinator = CaptureCoordinator(
            captureService: ScreenCaptureKitService(),
            ocrService: VisionTextRecognitionService(),
            issueKeyExtractor: IssueKeyExtractor(),
            urlBuilder: URLBuilder(),
            notificationService: notificationService,
            settings: settings,
            permissionsService: permissionsService,
            onPermissionMissing: { [permissionsWindowController] in
                permissionsWindowController.show()
            },
            onBaseURLMissing: { [weak self] in
                self?.promptForBaseURL()
            }
        )
        self.captureCoordinator = coordinator

        let hotkeyManager: CaptureHotkeyManaging = CaptureHotkeyManager()
        hotkeyManager.register {
            Task { @MainActor in
                coordinator.start()
            }
        }
        self.captureHotkeyManager = hotkeyManager

        // 첫 실행에서 한 번 시스템 권한 프롬프트가 뜬다 (이후엔 캐시된 결정 사용).
        Task { await notificationService.requestAuthorization() }

        // 화면 기록 권한 자동 안내: preflight만 호출(실제 TCC 프롬프트는 띄우지 않음).
        // 권한이 없으면 우리 안내 윈도우를 노출. 매 실행마다 검사 — 사용자가 권한을 회수해도 다음 실행에서 안내.
        if !permissionsService.hasScreenCapturePermission {
            Task { @MainActor [permissionsWindowController] in
                // 앱 초기화가 끝나도록 잠깐 대기.
                try? await Task.sleep(nanoseconds: 300_000_000)
                permissionsWindowController.show()
            }
        }
    }

    private func startPermissionMonitoring() {
        // Check permission status every 5 seconds
        // Created on MainActor, so the timer fires on the main run loop.
        permissionCheckTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self else { return }

                let currentPermission = AXIsProcessTrusted()

                // If permission was just granted
                if !self.hasAccessibilityPermission && currentPermission {
                    self.hasAccessibilityPermission = true
                    self.showPermissionGrantedNotification()
                }
                // If permission was revoked
                else if self.hasAccessibilityPermission && !currentPermission {
                    self.hasAccessibilityPermission = false
                    print("⚠️ Accessibility permission was revoked")
                }
            }
        }
    }

    private func showPermissionGrantedNotification() {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "접근성 권한이 부여되었습니다"
            alert.informativeText = "Baker가 정상적으로 작동하려면 앱을 재시작해야 합니다."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "지금 재시작")
            alert.addButton(withTitle: "나중에")

            if alert.runModal() == .alertFirstButtonReturn {
                Task { @MainActor in
                    do {
                        try await AppRelauncher().relaunch()
                    } catch {
                        self.showError("앱을 재시작하지 못했습니다: \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    /// 권한이 없으면 시스템 프롬프트를 띄우고 현재 상태를 반환한다.
    private func promptForAccessibilityPermission() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    private func showAccessibilityAlert() {
        let alert = NSAlert()
        alert.messageText = "접근성 권한 필요"
        alert.informativeText = "이 앱이 다른 앱의 창을 제어하려면 접근성 권한이 필요합니다.\n\n시스템 설정 > 개인정보 보호 및 보안 > 접근성에서 이 앱을 허용해주세요."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "시스템 설정 열기")
        alert.addButton(withTitle: "나중에")

        // LSUIElement 앱은 자동 활성화되지 않아 안내창이 다른 창 뒤에 가려질 수 있다.
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        bonfireFrames = (0...4).compactMap { loadBonfireFrame(index: $0) }

        if let button = statusItem?.button {
            button.image = bonfireFrames.first
            button.toolTip = "Baker"
        }

        observeBonfireAnimationConditions()
        updateBonfireAnimation()

        let menu = NSMenu()

        menu.addItem(NSMenuItem(title: "단축키", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "  ⌃⇧H : 왼쪽 절반", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "  ⌃⇧L : 오른쪽 절반", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "  ⌃⇧K : 위쪽 절반", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "  ⌃⇧J : 아래쪽 절반", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "  ⌃⇧↩ : 최대화", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "  ⌃⇧⌫ : 복원", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        // Jira 캡처 (핫키는 설정에서 변경 가능하므로 정적 단축키 표기는 생략)
        menu.addItem(NSMenuItem(title: "Jira 캡처 시작", action: #selector(startJiraCapture), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        // Auto-launch toggle
        let autoLaunchItem = NSMenuItem(title: "로그인 시 자동 실행", action: #selector(toggleAutoLaunch), keyEquivalent: "")
        autoLaunchItem.state = loginItemService.isEnabled ? .on : .off
        menu.addItem(autoLaunchItem)
        self.autoLaunchMenuItem = autoLaunchItem

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "설정...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "권한 설정...", action: #selector(openPermissions), keyEquivalent: ""))

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "종료", action: #selector(quit), keyEquivalent: "q"))

        // 메뉴를 열 때 자동 실행 체크 상태를 시스템 상태와 동기화 (설정 탭에서 바꿀 수 있으므로).
        menu.delegate = self

        statusItem?.menu = menu
    }

    // MARK: - Jira 캡처 / 설정 메뉴 액션

    @objc private func startJiraCapture() {
        captureCoordinator?.start()
    }

    @objc private func openSettings() {
        settingsWindowController?.show()
    }

    /// Base URL은 기본값이 없으므로 첫 캡처 전에 입력을 안내한다.
    private func promptForBaseURL() {
        let alert = NSAlert()
        alert.messageText = "Jira Base URL이 필요합니다"
        alert.informativeText = "설정의 \"Jira 캡처\" 탭에서 이슈 키 앞까지의 주소를 입력해주세요.\n예: https://your-jira.example.com/browse/"
        alert.addButton(withTitle: "설정 열기")
        alert.addButton(withTitle: "취소")

        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            openSettings()
        }
    }

    @objc private func openPermissions() {
        permissionsWindowController?.show()
    }

    // Menu bar icon target size in points; frames are supplied as 1x/2x pixel
    // art and scaled to this regardless of their native pixel dimensions.
    private static let bonfireIconSize = NSSize(width: 18, height: 18)

    private func loadBonfireFrame(index: Int) -> NSImage? {
        guard let url1x = Bundle.main.url(forResource: "bonfire_\(index)", withExtension: "png"),
              let url2x = Bundle.main.url(forResource: "bonfire_\(index)@2x", withExtension: "png"),
              let data1x = try? Data(contentsOf: url1x),
              let data2x = try? Data(contentsOf: url2x),
              let rep1x = NSBitmapImageRep(data: data1x),
              let rep2x = NSBitmapImageRep(data: data2x) else {
            return nil
        }

        rep1x.size = Self.bonfireIconSize
        rep2x.size = Self.bonfireIconSize

        let image = NSImage(size: Self.bonfireIconSize)
        image.addRepresentation(rep1x)
        image.addRepresentation(rep2x)
        image.isTemplate = true // adapts to light/dark menu bar automatically
        return image
    }

    /// 화면이 꺼졌거나 저전력 모드, "동작 줄이기" 상태에서는 배터리를 아끼려고 애니메이션을 멈춘다.
    private func observeBonfireAnimationConditions() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.areScreensAsleep = true
                self?.updateBonfireAnimation()
            }
        }
        workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.areScreensAsleep = false
                self?.updateBonfireAnimation()
            }
        }
        workspace.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateBonfireAnimation() }
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateBonfireAnimation() }
        }
    }

    private func updateBonfireAnimation() {
        let shouldAnimate = !areScreensAsleep
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if shouldAnimate {
            startBonfireAnimation()
        } else {
            bonfireAnimationTimer?.invalidate()
            bonfireAnimationTimer = nil
        }
    }

    private func startBonfireAnimation() {
        guard !bonfireFrames.isEmpty, bonfireAnimationTimer == nil else { return }

        // Created on MainActor, so the timer fires on the main run loop.
        bonfireAnimationTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self, let button = self.statusItem?.button else { return }
                self.bonfireFrameIndex = (self.bonfireFrameIndex + 1) % self.bonfireFrames.count
                button.image = self.bonfireFrames[self.bonfireFrameIndex]
            }
        }
        // 시스템이 다른 작업과 묶어 깨울 수 있도록 여유를 준다.
        bonfireAnimationTimer?.tolerance = 0.05
    }

    private func registerHotkeys() {
        // Ctrl + Shift modifiers
        let modifiers = UInt32(controlKey) | UInt32(shiftKey)
        let hotkeyManager = HotkeyManager.shared
        var failedShortcuts: [String] = []

        // Left Half: Ctrl+Shift+H
        let leftHalfOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_H,
            modifiers: modifiers,
            id: 1,
            handler: { [weak self] in
                print("Left Half hotkey pressed")
                self?.windowController.moveWindow(to: .leftHalf)
            }
        )
        if !leftHalfOK {
            failedShortcuts.append("⌃⇧H (왼쪽 절반)")
        }

        // Right Half: Ctrl+Shift+L
        let rightHalfOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_L,
            modifiers: modifiers,
            id: 2,
            handler: { [weak self] in
                print("Right Half hotkey pressed")
                self?.windowController.moveWindow(to: .rightHalf)
            }
        )
        if !rightHalfOK {
            failedShortcuts.append("⌃⇧L (오른쪽 절반)")
        }

        // Top Half: Ctrl+Shift+K
        let topHalfOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_K,
            modifiers: modifiers,
            id: 3,
            handler: { [weak self] in
                print("Top Half hotkey pressed")
                self?.windowController.moveWindow(to: .topHalf)
            }
        )
        if !topHalfOK {
            failedShortcuts.append("⌃⇧K (위쪽 절반)")
        }

        // Bottom Half: Ctrl+Shift+J
        let bottomHalfOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_J,
            modifiers: modifiers,
            id: 4,
            handler: { [weak self] in
                print("Bottom Half hotkey pressed")
                self?.windowController.moveWindow(to: .bottomHalf)
            }
        )
        if !bottomHalfOK {
            failedShortcuts.append("⌃⇧J (아래쪽 절반)")
        }

        // Maximize: Ctrl+Shift+Return
        let maximizeOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_Return,
            modifiers: modifiers,
            id: 5,
            handler: { [weak self] in
                print("Maximize hotkey pressed")
                self?.windowController.moveWindow(to: .maximize)
            }
        )
        if !maximizeOK {
            failedShortcuts.append("⌃⇧↩ (최대화)")
        }

        // Restore: Ctrl+Shift+Delete
        let restoreOK = hotkeyManager.registerHotkey(
            keyCode: HotkeyManager.kVK_Delete,
            modifiers: modifiers,
            id: 6,
            handler: { [weak self] in
                print("Restore hotkey pressed")
                self?.windowController.moveWindow(to: .restore)
            }
        )
        if !restoreOK {
            failedShortcuts.append("⌃⇧⌫ (복원)")
        }

        if !failedShortcuts.isEmpty {
            showHotkeyRegistrationFailure(failedShortcuts)
        }
    }

    private func showHotkeyRegistrationFailure(_ shortcuts: [String]) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "일부 단축키를 등록하지 못했습니다"
            alert.informativeText = "다음 단축키가 다른 앱에서 이미 사용 중일 수 있습니다:\n\n" + shortcuts.joined(separator: "\n")
            alert.alertStyle = .warning
            alert.addButton(withTitle: "확인")
            alert.runModal()
        }
    }

    // MARK: - Auto Launch Management

    @objc private func toggleAutoLaunch(_ sender: NSMenuItem) {
        do {
            try loginItemService.setEnabled(sender.state != .on)
        } catch {
            showError("자동 실행 설정을 변경하는데 실패했습니다: \(error.localizedDescription)")
        }
        sender.state = loginItemService.isEnabled ? .on : .off
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "오류"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = nil
        bonfireAnimationTimer?.invalidate()
        bonfireAnimationTimer = nil
    }
}

// MARK: - NSMenuDelegate
extension AppDelegate: NSMenuDelegate {

    func menuWillOpen(_ menu: NSMenu) {
        // 자동 실행 상태는 설정 탭에서도 변경될 수 있으므로 열 때마다 재조회.
        autoLaunchMenuItem?.state = loginItemService.isEnabled ? .on : .off
    }
}
