#!/bin/bash

# Build script for Baker app
#
# xcodegen으로 Xcode 프로젝트를 생성한 뒤 xcodebuild(Release, arm64 + x86_64)로 빌드하고,
# 산출물을 기존과 동일한 build/Baker.app 경로로 복사한다.
# (설치/업데이트 방법은 README 참고 — 이전과 동일)

set -e

APP_NAME="Baker"
BUILD_DIR="build"
DERIVED_DIR="DerivedData"

# xcode-select가 Command Line Tools를 가리키면 xcodebuild를 쓸 수 없으므로
# Xcode.app을 명시적으로 지정 (sudo xcode-select 불필요).
if ! xcodebuild -version >/dev/null 2>&1; then
    if [ -d "/Applications/Xcode.app" ]; then
        export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
    else
        echo "Error: Xcode가 필요합니다. App Store에서 Xcode를 설치하세요."
        exit 1
    fi
fi

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "Error: xcodegen이 필요합니다. 설치: brew install xcodegen"
    exit 1
fi

echo "Generating Xcode project..."
xcodegen generate

echo "Building $APP_NAME (Release)..."
xcodebuild \
    -project "$APP_NAME.xcodeproj" \
    -scheme "$APP_NAME" \
    -configuration Release \
    -destination "generic/platform=macOS" \
    -derivedDataPath "$DERIVED_DIR" \
    -quiet \
    ARCHS="arm64 x86_64" \
    ONLY_ACTIVE_ARCH=NO \
    build

# 한쪽 아키텍처가 빠진 앱이 배포되지 않도록 확인
for arch in arm64 x86_64; do
    if ! lipo "$DERIVED_DIR/Build/Products/Release/$APP_NAME.app/Contents/MacOS/$APP_NAME" -verify_arch "$arch"; then
        echo "Error: 빌드 결과에 $arch 아키텍처가 없습니다."
        exit 1
    fi
done

# Copy product to the same location as before
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cp -R "$DERIVED_DIR/Build/Products/Release/$APP_NAME.app" "$BUILD_DIR/"

echo "Build successful!"
echo "App bundle created at: $BUILD_DIR/$APP_NAME.app"
echo ""
echo "To run the app:"
echo "  open $BUILD_DIR/$APP_NAME.app"
echo ""
echo "To install to Applications folder:"
echo "  rm -rf /Applications/$APP_NAME.app && cp -R $BUILD_DIR/$APP_NAME.app /Applications/"
