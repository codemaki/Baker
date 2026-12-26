import Cocoa
import ApplicationServices
import os

@MainActor
class WindowController {

    enum WindowPosition: Equatable {
        case leftHalf
        case rightHalf
        case topHalf
        case bottomHalf
        case maximize
        case restore
    }

    /// Wraps an AXUIElement so it can be used as a Dictionary key (AXUIElement
    /// is a CFType, not natively Hashable).
    private struct WindowKey: Hashable {
        let element: AXUIElement

        static func == (lhs: WindowKey, rhs: WindowKey) -> Bool {
            CFEqual(lhs.element, rhs.element)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(CFHash(element))
        }
    }

    // Keyed per-window so restoring one window's frame can't clobber another
    // app's window with a stale saved frame.
    private var frameHistory = FrameHistory<WindowKey>()
    private var isShowingAccessibilityWarning = false

    private let logger = Logger(subsystem: "com.baker.app", category: "WindowManagement")

    func moveWindow(to position: WindowPosition) {
        // Check for accessibility permissions first
        if !AXIsProcessTrusted() {
            print("⚠️ Accessibility permissions not granted")
            showAccessibilityWarning()
            return
        }

        guard let app = NSWorkspace.shared.frontmostApplication,
              let window = getActiveWindow(for: app) else {
            print("Failed to get active window")
            return
        }

        // Get the screen where the window is currently located
        guard let screen = getScreenForWindow(window) else {
            print("Failed to get screen for window")
            return
        }

        let screenFrame = screen.visibleFrame
        let windowKey = WindowKey(element: window)

        // Remember where the user had THIS window, so "restore" returns there
        // even after several half/maximize operations in a row.
        if position != .restore, let currentFrame = getCurrentFrame(for: window) {
            frameHistory.willMove(windowKey, from: currentFrame)
        }

        let savedFrame = position == .restore ? frameHistory.takeOriginal(for: windowKey) : nil
        let axFrame = Self.targetFrame(
            for: position,
            screenFrame: screenFrame,
            previousAXFrame: savedFrame,
            primaryScreenHeight: getPrimaryScreenHeight()
        )
        setWindowFrame(window, to: axFrame)

        if position != .restore {
            // Apps may clamp the requested size, so remember the actual frame too.
            frameHistory.didMove(windowKey, to: [axFrame, getCurrentFrame(for: window)].compactMap { $0 })
        }
    }

    /// Returns AX coordinates for both calculated layouts and saved window frames.
    nonisolated static func targetFrame(
        for position: WindowPosition,
        screenFrame: CGRect,
        previousAXFrame: CGRect?,
        primaryScreenHeight: CGFloat
    ) -> CGRect {
        if position == .restore, let saved = previousAXFrame {
            return saved
        }
        let newFrame: CGRect
        switch position {
        case .leftHalf:
            newFrame = CGRect(
                x: screenFrame.minX,
                y: screenFrame.minY,
                width: screenFrame.width / 2,
                height: screenFrame.height
            )

        case .rightHalf:
            newFrame = CGRect(
                x: screenFrame.minX + screenFrame.width / 2,
                y: screenFrame.minY,
                width: screenFrame.width / 2,
                height: screenFrame.height
            )

        case .topHalf:
            newFrame = CGRect(
                x: screenFrame.minX,
                y: screenFrame.minY + screenFrame.height / 2,
                width: screenFrame.width,
                height: screenFrame.height / 2
            )

        case .bottomHalf:
            newFrame = CGRect(
                x: screenFrame.minX,
                y: screenFrame.minY,
                width: screenFrame.width,
                height: screenFrame.height / 2
            )

        case .maximize:
            newFrame = screenFrame

        case .restore:
            // No saved frame: center at 70% of the available screen size.
            let width = screenFrame.width * 0.7
            let height = screenFrame.height * 0.7
            newFrame = CGRect(
                x: screenFrame.minX + (screenFrame.width - width) / 2,
                y: screenFrame.minY + (screenFrame.height - height) / 2,
                width: width,
                height: height
            )
        }

        // Convert NSScreen coordinates back to AX coordinates
        return CGRect(
            x: newFrame.minX,
            y: primaryScreenHeight - newFrame.minY - newFrame.height,
            width: newFrame.width,
            height: newFrame.height
        )
    }

    private func getActiveWindow(for app: NSRunningApplication) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var value: AnyObject?

        let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &value)

        if result == .success, let window = value {
            return (window as! AXUIElement)
        }

        return nil
    }

    private func getCurrentFrame(for window: AXUIElement) -> CGRect? {
        var positionValue: AnyObject?
        var sizeValue: AnyObject?

        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeValue) == .success else {
            return nil
        }

        var position = CGPoint.zero
        var size = CGSize.zero

        AXValueGetValue(positionValue as! AXValue, .cgPoint, &position)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)

        return CGRect(origin: position, size: size)
    }

    private func setWindowFrame(_ window: AXUIElement, to frame: CGRect) {
        var position = frame.origin
        var size = frame.size

        if let positionValue = AXValueCreate(.cgPoint, &position),
           let sizeValue = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        }
    }

    /// AX's global coordinate origin (0, 0) is the top-left corner of the
    /// primary display (the one with the menu bar) — not the topmost edge
    /// across all displays. `NSScreen.screens.first` is guaranteed to be that
    /// primary display (frame.origin == .zero), so its height is the correct
    /// anchor for AX <-> NSScreen conversion, even when a secondary display is
    /// taller or positioned above the primary one.
    private func getPrimaryScreenHeight() -> CGFloat {
        return NSScreen.screens.first?.frame.height ?? 0
    }

    private func convertAXFrameToNSScreen(_ axFrame: CGRect) -> CGRect {
        let primaryHeight = getPrimaryScreenHeight()

        // Convert from AX coordinates (top-left origin) to NSScreen coordinates (bottom-left origin)
        let nsY = primaryHeight - axFrame.origin.y - axFrame.height

        return CGRect(x: axFrame.origin.x, y: nsY, width: axFrame.width, height: axFrame.height)
    }

    private func showAccessibilityWarning() {
        // 단축키를 여러 번 눌러도 경고창은 하나만 띄운다.
        guard !isShowingAccessibilityWarning else { return }
        isShowingAccessibilityWarning = true

        // DispatchQueue.main 블록 안에서 runModal()을 부르면 닫을 때까지 메인 큐가 멈추므로 런루프에서 실행.
        RunLoop.main.perform {
            MainActor.assumeIsolated {
                defer { self.isShowingAccessibilityWarning = false }

                let alert = NSAlert()
                alert.messageText = "접근성 권한이 필요합니다"
                alert.informativeText = "Baker가 창을 제어하려면 접근성 권한이 필요합니다.\n\n시스템 설정 > 개인정보 보호 및 보안 > 접근성에서 Baker를 허용한 후 앱을 재시작해주세요."
                alert.alertStyle = .warning
                alert.addButton(withTitle: "시스템 설정 열기")
                alert.addButton(withTitle: "취소")

                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
            }
        }
    }

    private func getScreenForWindow(_ window: AXUIElement) -> NSScreen? {
        guard let axFrame = getCurrentFrame(for: window) else {
            logger.debug("Could not get window frame, using main screen")
            return NSScreen.main
        }

        // Convert AX coordinates to NSScreen coordinates
        let windowFrame = convertAXFrameToNSScreen(axFrame)

        logger.debug("Window frame (AX coords): \(String(describing: axFrame), privacy: .public)")
        logger.debug("Window frame (NS coords): \(String(describing: windowFrame), privacy: .public)")
        logger.debug("Available screens: \(String(describing: NSScreen.screens.count), privacy: .public)")

        // Find which screen contains the window's center point
        for (index, screen) in NSScreen.screens.enumerated() {
            logger.debug("Screen \(String(describing: index), privacy: .public): frame=\(String(describing: screen.frame), privacy: .public)")

            let windowCenter = CGPoint(x: windowFrame.midX, y: windowFrame.midY)

            if screen.frame.contains(windowCenter) {
                logger.debug("Using screen \(String(describing: index), privacy: .public) (center: \(String(describing: windowCenter), privacy: .public))")
                return screen
            }
        }

        // If still not found, find the screen with the most overlap
        logger.debug("No screen contains window center, checking for overlap...")
        var bestScreen: NSScreen?
        var maxOverlap: CGFloat = 0

        for (index, screen) in NSScreen.screens.enumerated() {
            let intersection = windowFrame.intersection(screen.frame)
            let overlap = intersection.width * intersection.height
            logger.debug("Screen \(String(describing: index), privacy: .public) overlap: \(String(describing: overlap), privacy: .public)")
            if overlap > maxOverlap {
                maxOverlap = overlap
                bestScreen = screen
            }
        }

        if let screen = bestScreen, maxOverlap > 0 {
            logger.debug("Using screen with most overlap: \(String(describing: maxOverlap), privacy: .public)")
            return screen
        }

        // Final fallback to main screen
        logger.debug("Using main screen as final fallback")
        return NSScreen.main
    }
}
