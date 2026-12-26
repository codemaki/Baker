import ApplicationServices
import SwiftUI

// MARK: - 일반 설정 탭
/// 기능 공통 설정: 로그인 시 자동 실행 + 권한 상태.
/// 자동 시작은 `SMAppService` 시스템 상태가 source of truth이라 별도 `@State`로 동기화.
struct GeneralSettingsTab: View {

    let loginItemService: LoginItemServicing
    let permissionsService: PermissionsServicing

    // MARK: 시스템 상태 미러
    @State private var loginItemEnabled: Bool = false
    @State private var hasAccessibility: Bool = false
    @State private var hasScreenCapture: Bool = false

    var body: some View {
        Form {
            Section("자동 시작") {
                Toggle("로그인 시 Baker 자동 실행", isOn: Binding(
                    get: { loginItemEnabled },
                    // 사용자가 직접 바꿀 때만 등록/해제한다 (화면을 열 때의 상태 동기화는 제외).
                    set: { newValue in
                        do {
                            try loginItemService.setEnabled(newValue)
                        } catch {
                            NSLog("[Baker] login item toggle error: %@", String(describing: error))
                        }
                        loginItemEnabled = loginItemService.isEnabled
                    }
                ))
            }

            Section("권한") {
                permissionRow(
                    name: "손쉬운 사용(접근성)",
                    detail: "창 제어 단축키에 필요",
                    granted: hasAccessibility
                ) {
                    openAccessibilitySettings()
                }

                permissionRow(
                    name: "화면 기록",
                    detail: "Jira 캡처(OCR)에 필요",
                    granted: hasScreenCapture
                ) {
                    permissionsService.openSystemSettings()
                }

                Text("권한을 변경한 뒤에는 앱을 재시작해야 적용됩니다.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            loginItemEnabled = loginItemService.isEnabled
            refreshPermissions()
        }
        // 1초마다 폴링: 사용자가 시스템 설정에서 토글하면 라벨이 자동 업데이트.
        .task {
            while !Task.isCancelled {
                refreshPermissions()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    // MARK: - 권한 행
    private func permissionRow(
        name: String,
        detail: String,
        granted: Bool,
        openSettings: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("시스템 설정 열기") {
                openSettings()
            }
            .disabled(granted)
        }
    }

    private func refreshPermissions() {
        hasAccessibility = AXIsProcessTrusted()
        hasScreenCapture = permissionsService.hasScreenCapturePermission
    }

    private func openAccessibilitySettings() {
        let urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}
