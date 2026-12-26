import AppKit

// MARK: - 포커스 복원
/// Baker가 활성화되기 전에 쓰던 앱을 기억했다가 되돌린다.
/// 되돌리지 않으면 Baker가 활성 상태로 남아 창 단축키가 대상 창을 찾지 못한다.
@MainActor
struct FocusRestorer {

    private let previousApp: NSRunningApplication?

    /// Baker를 활성화하기 전에 생성해야 한다.
    init() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        previousApp = frontmost == .current ? nil : frontmost
    }

    func restore() {
        // 그 사이 사용자가 다른 앱으로 옮겨 갔다면 포커스를 빼앗지 않는다.
        guard let previousApp, !previousApp.isTerminated, NSApp.isActive else { return }
        NSApp.yieldActivation(to: previousApp)
        previousApp.activate(from: .current)
    }
}
