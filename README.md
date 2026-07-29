# Baker 🧁

macOS에서 키보드 단축키로 창을 제어하는 메뉴바 앱입니다.

## 기능

- **⌃⇧H** (Control + Shift + H): 창을 화면 왼쪽 절반으로 이동
- **⌃⇧L** (Control + Shift + L): 창을 화면 오른쪽 절반으로 이동
- **⌃⇧K** (Control + Shift + K): 창을 화면 위쪽 절반으로 이동
- **⌃⇧J** (Control + Shift + J): 창을 화면 아래쪽 절반으로 이동
- **⌃⇧↩** (Control + Shift + Enter): 창 최대화
- **⌃⇧⌫** (Control + Shift + Delete): 창 복원 (이전 크기로)

## 빌드 방법

```bash
chmod +x build.sh
./build.sh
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
cp -r build/Baker.app /Applications/
open /Applications/Baker.app
```

## 접근성 권한 설정

macOS는 앱의 **경로/서명**을 기준으로 접근성 권한을 관리합니다. 즉,
`build/Baker.app`에 권한을 허용했더라도 `/Applications/Baker.app`으로 복사한
버전은 별도로 다시 허용해야 하며, 재빌드로 바이너리가 바뀌어도 다시 허용이
필요할 수 있습니다.

1. **시스템 설정** > **개인정보 보호 및 보안** > **접근성** 으로 이동
2. 왼쪽 하단의 🔒 자물쇠를 클릭하고 비밀번호 입력
3. **Baker** (터미널에서 직접 실행한 경우 **Terminal**)를 찾아 체크 활성화
4. 앱을 재시작

## 사용 방법

1. 앱이 실행되면 메뉴바에 모닥불 애니메이션 아이콘이 나타납니다
2. 아이콘을 클릭하면 단축키 목록과 "로그인 시 자동 실행" 메뉴를 볼 수 있습니다
3. 제어하고 싶은 창을 활성화(클릭)한 후 단축키를 누르세요

> "로그인 시 자동 실행"은 **현재 실행 중인 앱의 경로**를 기준으로 등록됩니다.
> `build/` 폴더의 임시 빌드에서 켠 상태로 그 폴더를 지우거나 재빌드하면
> 자동 실행이 깨질 수 있으니, `/Applications`에 설치한 버전에서 켜는 것을
> 권장합니다.

## 시스템 요구사항

- macOS 13.0 (Ventura) 이상 (로그인 항목 자동 실행에 `SMAppService` 사용)
- Xcode Command Line Tools (Swift 컴파일러)

## 문제 해결

### 단축키가 작동하지 않는 경우
- 접근성 권한이 제대로 설정되었는지 확인 (설치 경로가 바뀌었다면 재승인 필요)
- 앱을 재시작
- 시스템을 재시동
- 디버그 로그 확인: `~/Library/Logs/Baker/baker_debug.log`

### 빌드가 실패하는 경우
Xcode Command Line Tools 설치:
```bash
xcode-select --install
```

## 라이선스

MIT License
