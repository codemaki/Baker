import KeyboardShortcuts
import SwiftUI

// MARK: - Jira 캡처 설정 탭
/// 통합 설정 윈도우의 "Jira 캡처" 탭에 노출되는 설정 폼.
/// 모든 값은 `@AppStorage`로 즉시 영속화되며, Coordinator는 다음 캡처 시 자동으로 새 값을 읽는다.
struct JiraCaptureSettingsTab: View {

    // MARK: 영속 상태
    @AppStorage(AppSettingsKeys.baseURL)
    private var baseURL: String = AppSettingsDefaults.baseURL

    @AppStorage(AppSettingsKeys.projectKeys)
    private var projectKeys: String = AppSettingsDefaults.projectKeys

    @AppStorage(AppSettingsKeys.ocrLanguageEnglish)
    private var useEnglish: Bool = AppSettingsDefaults.useEnglish

    @AppStorage(AppSettingsKeys.ocrLanguageKorean)
    private var useKorean: Bool = AppSettingsDefaults.useKorean

    @AppStorage(AppSettingsKeys.postCaptureAction)
    private var postCaptureAction: PostCaptureAction = AppSettingsDefaults.postCaptureAction

    @AppStorage(AppSettingsKeys.showMultiMatchPicker)
    private var showMultiMatchPicker: Bool = AppSettingsDefaults.showMultiMatchPicker

    var body: some View {
        Form {
            Section("Jira") {
                TextField(
                    "Base URL",
                    text: $baseURL,
                    prompt: Text("https://your-jira.example.com/browse/")
                )
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .help("이슈 키 바로 앞까지의 전체 URL을 입력하세요. 끝 슬래시 유무는 자동 처리됩니다.")

                TextField(
                    "프로젝트 키 (선택)",
                    text: $projectKeys,
                    prompt: Text("PROJ, ABC")
                )
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .help("쉼표로 구분해 입력하면 해당 프로젝트의 이슈 키만 인식합니다. 비워 두면 UTF-8 같은 흔한 용어만 제외하고 모두 인식합니다.")
            }

            Section("글로벌 핫키") {
                KeyboardShortcuts.Recorder(for: .captureRegion)
            }

            Section("OCR 인식 언어") {
                Toggle("영어 (en-US)", isOn: $useEnglish)
                Toggle("한국어 (ko-KR)", isOn: $useKorean)
            }

            Section("캡처 후 동작") {
                Picker("", selection: $postCaptureAction) {
                    ForEach(PostCaptureAction.allCases) { action in
                        Text(action.label).tag(action)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()

                Toggle("여러 매치 시 선택 UI 표시", isOn: $showMultiMatchPicker)
                    .help("화면에 두 개 이상의 Jira 키가 보일 때, 어느 키를 사용할지 묻는 다이얼로그를 표시합니다. 끄면 첫 번째 매치를 자동 사용.")
            }
        }
        .formStyle(.grouped)
    }
}
