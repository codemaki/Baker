# Baker 🧁

macOS에서 키보드 단축키로 창을 제어하고, 화면 캡처로 Jira 이슈를 여는 메뉴바 앱입니다.

## 기능

### 창 제어

- **⌃⇧H** (Control + Shift + H): 창을 화면 왼쪽 절반으로 이동
- **⌃⇧L** (Control + Shift + L): 창을 화면 오른쪽 절반으로 이동
- **⌃⇧K** (Control + Shift + K): 창을 화면 위쪽 절반으로 이동
- **⌃⇧J** (Control + Shift + J): 창을 화면 아래쪽 절반으로 이동
- **⌃⇧↩** (Control + Shift + Enter): 창 최대화
- **⌃⇧⌫** (Control + Shift + Delete): 창 복원 (단축키로 옮기기 전의 위치와 크기로)

### Jira 캡처

화면 영역을 캡처해 OCR로 Jira 이슈 키(`PROJ-1234` 등)를 추출하고, 해당 이슈
페이지를 기본 브라우저에서 엽니다.

> 처음 사용할 때 메뉴바 → "설정..." → "Jira 캡처" 탭에서 Base URL을 입력하세요
> (예: `https://your-jira.example.com/browse/`). 기본값은 비어 있습니다.

1. 메뉴바 아이콘 → "Jira 캡처 시작" 또는 글로벌 단축키 **⌘⇧J** (설정에서 변경 가능)
2. 화면이 어두워지고 십자 커서 등장 → Jira 키가 보이는 영역을 드래그
3. 마우스를 떼면 OCR이 키를 인식하고 `{Base URL}{키}` 페이지를 엽니다
4. `Esc`로 언제든 취소

메뉴바 → "설정..."에서 Base URL, 인식할 프로젝트 키, 캡처 단축키, OCR 언어(영어/한국어), 캡처 후
동작(URL 열기 / 클립보드 복사 / 둘 다), 여러 키 매치 시 선택 UI 여부를 바꿀 수
있습니다.

## 빌드 방법

빌드에는 Xcode와 [xcodegen](https://github.com/yonaskolb/XcodeGen)이 필요합니다:

```bash
brew install xcodegen
```

```bash
chmod +x build.sh
./build.sh
```

`.xcodeproj`는 `project.yml`로부터 자동 생성됩니다(git 미추적). 파일 추가는
`Baker/` 디렉터리에 두면 자동 인식되며, 의존성/빌드 설정은 `project.yml` 수정
후 다시 빌드하면 됩니다.

### 테스트

```bash
xcodegen generate
xcodebuild -project Baker.xcodeproj -scheme Baker -destination 'platform=macOS' test
```

## 실행 방법

```bash
open build/Baker.app
```

## 설치 방법

빌드 폴더의 앱은 개발/테스트용입니다. 정식으로 쓰려면 Applications 폴더에 복사해서 실행하세요:

```bash
cp -r build/Baker.app /Applications/
open /Applications/Baker.app
```

> `build/Baker.app`을 실행 중이었다면 먼저 종료(메뉴바 아이콘 > 종료, 또는
> `pkill -f "build/Baker.app/Contents/MacOS/Baker"`)한 뒤 복사하세요.

## 업데이트 방법

코드를 수정한 뒤 정식 설치본을 갱신할 때:

```bash
./build.sh
pkill -f "/Applications/Baker.app/Contents/MacOS/Baker"
rm -rf /Applications/Baker.app
cp -R build/Baker.app /Applications/
open /Applications/Baker.app
```

> 기존 앱을 지우지 않고 덮어쓰면 이전 버전의 파일이 남아 서명이 깨질 수 있습니다.

## 권한 설정

macOS는 앱의 **경로/서명**을 기준으로 권한을 관리합니다. 즉,
`build/Baker.app`에 권한을 허용했더라도 `/Applications/Baker.app`으로 복사한
버전은 별도로 다시 허용해야 하며, 재빌드로 바이너리가 바뀌어도 다시 허용이
필요할 수 있습니다. 현재 권한 상태는 메뉴바 → "설정..." → 일반 탭에서 확인할
수 있습니다.

### 접근성 (창 제어에 필요)

1. **시스템 설정** > **개인정보 보호 및 보안** > **접근성** 으로 이동
2. 왼쪽 하단의 🔒 자물쇠를 클릭하고 비밀번호 입력
3. **Baker** (터미널에서 직접 실행한 경우 **Terminal**)를 찾아 체크 활성화
4. 앱을 재시작

#### macOS 27.3 이상

이 권한의 이름이 **시스템 및 앱 보호 기능 오버라이드**로 바뀌었습니다. **시스템 설정** >
**개인정보 보호 및 보안** > **시스템 및 앱 보호 기능 오버라이드**에서 Baker를 허용하세요.

- **앱 선택**: 고른 앱의 창만 제어합니다. 고르지 않은 앱에서는 단축키가 동작하지 않습니다.
- **시스템 보호 기능 오버라이드**: 모든 앱의 창을 제어합니다. macOS가 모든 데이터 접근을
  포함한 넓은 권한을 함께 부여하므로 경고 내용을 확인하고 선택하세요.

### 화면 기록 (Jira 캡처에 필요)

첫 실행 시 화면 기록 권한 안내 윈도우가 뜹니다. **시스템 설정** > **개인정보
보호 및 보안** > **화면 기록**에서 Baker를 켜고 앱을 재시작하세요. 권한 없이
캡처를 시도하면 같은 안내 윈도우가 다시 뜨며, 메뉴바 → "권한 설정..."으로도
열 수 있습니다.

## 사용 방법

1. 앱이 실행되면 메뉴바에 모닥불 애니메이션 아이콘이 나타납니다
2. 아이콘을 클릭하면 단축키 목록, "Jira 캡처 시작", "로그인 시 자동 실행",
   "설정...", "권한 설정..." 메뉴를 볼 수 있습니다
3. 제어하고 싶은 창을 활성화(클릭)한 후 단축키를 누르세요

> "로그인 시 자동 실행"은 **현재 실행 중인 앱의 경로**를 기준으로 등록됩니다.
> `build/` 폴더의 임시 빌드에서 켠 상태로 그 폴더를 지우거나 재빌드하면
> 자동 실행이 깨질 수 있으니, `/Applications`에 설치한 버전에서 켜는 것을
> 권장합니다.

## 시스템 요구사항

- macOS 14.0 (Sonoma) 이상 (Jira 캡처의 `ScreenCaptureKit` 요구)
- 빌드 시: Xcode 15+ / xcodegen (`brew install xcodegen`)

## 문제 해결

### 단축키가 작동하지 않는 경우
- 접근성 권한이 제대로 설정되었는지 확인 (설치 경로가 바뀌었다면 재승인 필요)
- 앱을 재시작
- 시스템을 재시동
- 디버그 로그 확인: `log stream --level debug --predicate 'subsystem == "com.baker.app"'`

### 빌드가 실패하는 경우
- Xcode가 설치되어 있는지 확인 (App Store). `xcode-select`가 Command Line
  Tools를 가리키고 있어도 `build.sh`가 `/Applications/Xcode.app`을 자동으로
  사용합니다.
- xcodegen 설치 확인: `brew install xcodegen`

## 아키텍처

```
Baker/
├── App/                      # main.swift, AppDelegate (메뉴바 + 기능 조립)
├── Features/
│   ├── WindowManagement/     # 창 제어 (Carbon 핫키 + Accessibility API)
│   └── JiraCapture/          # 영역 캡처 → OCR → 이슈 키 추출 → URL 열기
├── Settings/                 # 통합 설정 윈도우 (탭 구조) + 로그인 항목 서비스
└── Resources/                # 앱 아이콘, 모닥불 메뉴바 아이콘 프레임
```

새 기능을 추가할 때는 `Features/<기능>/` 폴더를 만들고, AppDelegate에서
의존성을 조립해 메뉴 항목을 추가하고, `Settings/SettingsRootView.swift`에
설정 탭을 하나 추가하면 됩니다.

## 라이선스

MIT License
