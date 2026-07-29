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

Applications 폴더에 복사:

```bash
cp -r build/Baker.app /Applications/
```

그 다음 Applications 폴더에서 Baker 앱을 실행하세요.

## 접근성 권한 설정

앱을 처음 실행하면 접근성 권한을 요청합니다. 다음 단계를 따라주세요:

1. **시스템 설정** > **개인정보 보호 및 보안** > **접근성** 으로 이동
2. 왼쪽 하단의 🔒 자물쇠를 클릭하고 비밀번호 입력
3. **Baker** 또는 **Terminal** (터미널에서 실행한 경우)을 찾아 체크 활성화
4. 앱을 재시작

## 사용 방법

1. 앱이 실행되면 메뉴바에 🧁 아이콘이 나타납니다
2. 아이콘을 클릭하면 단축키 목록을 볼 수 있습니다
3. 제어하고 싶은 창을 활성화(클릭)한 후 단축키를 누르세요

## 시스템 요구사항

- macOS 13.0 (Ventura) 이상 (로그인 항목 자동 실행에 `SMAppService` 사용)
- Xcode Command Line Tools (Swift 컴파일러)

## 문제 해결

### 단축키가 작동하지 않는 경우
- 접근성 권한이 제대로 설정되었는지 확인
- 앱을 재시작
- 시스템을 재시동

### 빌드가 실패하는 경우
Xcode Command Line Tools 설치:
```bash
xcode-select --install
```

## 라이선스

MIT License
