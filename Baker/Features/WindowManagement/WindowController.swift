import Cocoa
import ApplicationServices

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
    private var previousFrames: [WindowKey: CGRect] = [:]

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

        // Remember the frame before repositioning so "restore" can undo
        // whichever operation (half/maximize) was last applied to THIS window.
        if position != .restore, let currentFrame = getCurrentFrame(for: window) {
            previousFrames[windowKey] = currentFrame
        }

        let savedFrame = position == .restore ? previousFrames.removeValue(forKey: windowKey) : nil
        let axFrame = Self.targetFrame(
            for: position,
            screenFrame: screenFrame,
            previousAXFrame: savedFrame,
            primaryScreenHeight: getPrimaryScreenHeight()
        )
        setWindowFrame(window, to: axFrame)
    }

    /// Returns AX coordinates for both calculated layouts and saved window frames.
    static func targetFrame(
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

    // Rotate the debug log once it crosses this size so it can't grow unbounded.
    private let maxLogFileSize: UInt64 = 1_000_000

    // Standard per-app log location (~/Library/Logs/Baker/) instead of dumping
    // a dotfile-adjacent file straight into the home directory.
    private func logFileURL() -> URL? {
        guard let logsDir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("Baker", isDirectory: true) else {
            return nil
        }
        try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        return logsDir.appendingPathComponent("baker_debug.log")
    }

    private func logToFile(_ message: String) {
        guard let logURL = logFileURL() else { return }
        let logPath = logURL.path
        let timestamp = Date()
        let logMessage = "[\(timestamp)] \(message)\n"
        guard let data = logMessage.data(using: .utf8) else { return }

        if let attrs = try? FileManager.default.attributesOfItem(atPath: logPath),
           let size = attrs[.size] as? UInt64,
           size > maxLogFileSize {
            try? FileManager.default.removeItem(atPath: logPath)
        }

        if let fileHandle = FileHandle(forWritingAtPath: logPath) {
            fileHandle.seekToEndOfFile()
            fileHandle.write(data)
            fileHandle.closeFile()
        } else {
            try? data.write(to: logURL)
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
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "접근성 권한이 필요합니다"
            alert.informativeText = "Baker가 창을 제어하려면 접근성 권한이 필요합니다.\n\n시스템 설정 > 개인정보 보호 및 보안 > 접근성에서 Baker를 허용한 후 앱을 재시작해주세요."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "시스템 설정 열기")
            alert.addButton(withTitle: "취소")

            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
        }
    }

    private func getScreenForWindow(_ window: AXUIElement) -> NSScreen? {
        guard let axFrame = getCurrentFrame(for: window) else {
            logToFile("⚠️ Could not get window frame, using main screen")
            return NSScreen.main
        }

        // Convert AX coordinates to NSScreen coordinates
        let windowFrame = convertAXFrameToNSScreen(axFrame)

        logToFile("🪟 Window frame (AX coords): \(axFrame)")
        logToFile("🪟 Window frame (NS coords): \(windowFrame)")
        logToFile("🖥️  Available screens: \(NSScreen.screens.count)")

        // Find which screen contains the window's center point
        for (index, screen) in NSScreen.screens.enumerated() {
            logToFile("  Screen \(index): frame=\(screen.frame)")

            let windowCenter = CGPoint(x: windowFrame.midX, y: windowFrame.midY)

            if screen.frame.contains(windowCenter) {
                logToFile("✅ Using screen \(index) (center: \(windowCenter))")
                return screen
            }
        }

        // If still not found, find the screen with the most overlap
        logToFile("⚠️ No screen contains window center, checking for overlap...")
        var bestScreen: NSScreen?
        var maxOverlap: CGFloat = 0

        for (index, screen) in NSScreen.screens.enumerated() {
            let intersection = windowFrame.intersection(screen.frame)
            let overlap = intersection.width * intersection.height
            logToFile("  Screen \(index) overlap: \(overlap)")
            if overlap > maxOverlap {
                maxOverlap = overlap
                bestScreen = screen
            }
        }

        if let screen = bestScreen, maxOverlap > 0 {
            logToFile("✅ Using screen with most overlap: \(maxOverlap)")
            return screen
        }

        // Final fallback to main screen
        logToFile("⚠️ Using main screen as final fallback")
        return NSScreen.main
    }
}
