import Cocoa
import ApplicationServices

class WindowController {

    enum WindowPosition {
        case leftHalf
        case rightHalf
        case topHalf
        case bottomHalf
        case maximize
        case restore
    }

    private var previousFrame: CGRect?

    func moveWindow(to position: WindowPosition) {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let window = getActiveWindow(for: app) else {
            print("Failed to get active window")
            return
        }

        guard let screen = NSScreen.main else {
            print("Failed to get main screen")
            return
        }

        let screenFrame = screen.visibleFrame
        var newFrame: CGRect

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
                y: screenFrame.minY,
                width: screenFrame.width,
                height: screenFrame.height / 2
            )

        case .bottomHalf:
            newFrame = CGRect(
                x: screenFrame.minX,
                y: screenFrame.minY + screenFrame.height / 2,
                width: screenFrame.width,
                height: screenFrame.height / 2
            )

        case .maximize:
            // Save current frame before maximizing
            if let currentFrame = getCurrentFrame(for: window) {
                previousFrame = currentFrame
            }
            newFrame = screenFrame

        case .restore:
            // Restore to previous frame if available
            if let saved = previousFrame {
                newFrame = saved
                previousFrame = nil
            } else {
                // Default to center with 70% size
                let width = screenFrame.width * 0.7
                let height = screenFrame.height * 0.7
                newFrame = CGRect(
                    x: screenFrame.minX + (screenFrame.width - width) / 2,
                    y: screenFrame.minY + (screenFrame.height - height) / 2,
                    width: width,
                    height: height
                )
            }
        }

        setWindowFrame(window, to: newFrame)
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
}
