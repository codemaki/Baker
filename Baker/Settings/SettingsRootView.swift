import SwiftUI

// MARK: - 통합 설정 루트
/// 기능별 설정을 탭으로 묶는 컨테이너.
/// 새 기능을 추가할 때는 여기에 탭 하나를 추가하면 된다 (Features/<기능>/Settings/ 아래에 탭 뷰 배치).
struct SettingsRootView: View {

    let loginItemService: LoginItemServicing
    let permissionsService: PermissionsServicing

    var body: some View {
        TabView {
            GeneralSettingsTab(
                loginItemService: loginItemService,
                permissionsService: permissionsService
            )
            .tabItem {
                Label("일반", systemImage: "gearshape")
            }

            JiraCaptureSettingsTab()
                .tabItem {
                    Label("Jira 캡처", systemImage: "text.viewfinder")
                }
        }
        .frame(minWidth: 520, idealWidth: 560, minHeight: 460)
    }
}
