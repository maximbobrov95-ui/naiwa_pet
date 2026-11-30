#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

NATIVE_ONLY=0
if [ "${1:-}" = "--native-only" ]; then
  NATIVE_ONLY=1
fi

if ! command -v swiftc >/dev/null 2>&1; then
  echo "未找到 swiftc，请先在终端运行: xcode-select --install"
  exit 1
fi

REQUIRED_ASSETS=(
  "assets/idle.png"
  "assets/idle_no_pupil.png"
  "assets/eye_pupil.png"
  "assets/blink.png"
  "assets/chew.png"
  "assets/mouth.png"
  "assets/hold.png"
  "assets/sad.png"
  "assets/rest.png"
  "assets/peek.png"
  "assets/laugh1.png"
  "assets/laugh2.png"
  "assets/laugh3.png"
  "assets/laugh4.png"
  "assets/laugh5.png"
  "assets/laugh6.png"
  "assets/walk1.png"
  "assets/walk2.png"
  "assets/walk3.png"
  "assets/walk4.png"
  "assets/walk5.png"
  "assets/walk6.png"
  "assets/walk7.png"
  "assets/walk8.png"
  "assets/look_front.png"
  "assets/look_listen.png"
  "assets/point.png"
  "assets/peace.png"
  "assets/look1.png"
  "assets/look2.png"
  "assets/look3.png"
  "assets/run1.png"
  "assets/run2.png"
  "assets/run3.png"
  "assets/run4.png"
  "assets/run5.png"
  "assets/run6.png"
  "assets/wave1.png"
  "assets/wave2.png"
  "assets/wave3.png"
  "assets/wave4.png"
  "assets/clap1.png"
  "assets/clap2.png"
  "assets/clap3.png"
  "assets/clap4.png"
  "assets/think1.png"
  "assets/think2.png"
  "assets/think3.png"
  "assets/think4.png"
  "assets/dance1.png"
  "assets/dance2.png"
  "assets/dance3.png"
  "assets/dance4.png"
  "assets/dance5.png"
  "assets/dance6.png"
  "assets/naishu_idle.png"
  "assets/naishu_hello.png"
  "assets/naishu_act1.png"
  "assets/naishu_act2.png"
  "assets/naishu_act3.png"
  "assets/naishu_act4.png"
  "assets/naishu_act5.png"
  "assets/naishu_act6.png"
  "assets/naigou_idle.png"
  "assets/naigou_act1.png"
  "assets/naigou_act2.png"
  "assets/naigou_act3.png"
  "assets/naigou_act4.png"
  "assets/naigou_act5.png"
  "assets/naigou_act6.png"
  "assets/naidan_idle.png"
  "assets/naidan_act1.png"
  "assets/naidan_act2.png"
  "assets/naidan_act3.png"
  "assets/naidan_act4.png"
  "assets/naidan_act5.png"
  "assets/naidan_act6.png"
  "assets/naiji_idle.png"
  "assets/naiji_act1.png"
  "assets/naiji_act2.png"
  "assets/naiji_act3.png"
  "assets/naiji_act4.png"
  "assets/naiji_act5.png"
  "assets/naiji_act6.png"
  "assets/baji.wav"
  "assets/gulp.wav"
  "assets/laugh.wav"
  "assets/cry.wav"
  "assets/step.wav"
  "assets/slurp.wav"
  "assets/burp.wav"
  "assets/naishu_voice.wav"
  "assets/naigou_voice.wav"
  "assets/naidan_voice.wav"
  "assets/naiji_voice.wav"
  "assets/naiji_music.wav"
  "assets/idle_belly.png"
  "assets/hand_dance1.png"
  "assets/hand_dance2.png"
  "assets/hand_dance3.png"
  "assets/hand_dance4.png"
  "assets/hand_dance5.png"
  "assets/hand_dance6.png"
  "assets/hand_dance7.png"
  "assets/hand_dance8.png"
  "assets/hand_dance9.png"
  "assets/hand_dance10.png"
  "assets/hand_dance11.png"
  "assets/hand_dance12.png"
  "assets/hand_dance13.png"
  "assets/hand_dance14.png"
  "assets/hand_dance15.png"
  "assets/hand_dance16.png"
  "assets/seq_pose.png"
  "assets/seq_angry.png"
  "assets/seq_phone.png"
  "assets/feed_cheer.png"
  "assets/sleep_lie1.png"
  "assets/sleep_lie2.png"
  "assets/sleep_lie3.png"
  "assets/sleep_lie4.png"
  "assets/sleep_flat.png"
  "assets/hand_dance_bgm.wav"
)

for f in "${REQUIRED_ASSETS[@]}"; do
  if [ ! -s "$f" ]; then
    echo "缺少或空的必需资源文件: $f"
    exit 1
  fi
done

ICON_SRC="assets/app_icon.png"
if [ ! -s "$ICON_SRC" ]; then
  ICON_SRC="assets/idle.png"
fi

APP_NAME="奶蛙文件删除器.app"
EXEC_NAME="NaiwaFileDeleter"
DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"
STAGE_DIR="$(mktemp -d "$DIST_DIR/.stage.XXXXXX")"
trap 'rm -rf "$STAGE_DIR"' EXIT

STAGE_APP="$STAGE_DIR/$APP_NAME"
CONTENTS_DIR="$STAGE_APP/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$STAGE_DIR/AppIcon.iconset"
STAGE_ZIP="$STAGE_DIR/naiwa-file-deleter-macos.zip"

mkdir -p "$MACOS_DIR" "$RES_DIR/assets" "$ICONSET_DIR"

echo "[1/5] 生成应用图标 AppIcon.icns..."
sips -z 16 16     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16.png" >/dev/null
sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16@2x.png" >/dev/null
sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32.png" >/dev/null
sips -z 64 64     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32@2x.png" >/dev/null
sips -z 128 128   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128.png" >/dev/null
sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256.png" >/dev/null
sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"

echo "[2/5] 编译 Swift 源码..."
if [ "$NATIVE_ONLY" -eq 1 ]; then
  ARCH="$(uname -m)"
  swiftc -O -target "${ARCH}-apple-macos12.0" -framework Cocoa src/main.swift -o "$MACOS_DIR/$EXEC_NAME"
  echo "  -> 已生成本机架构二进制 (${ARCH})"
else
  swiftc -O -target arm64-apple-macos12.0 -framework Cocoa src/main.swift -o "$STAGE_DIR/${EXEC_NAME}_arm64"
  swiftc -O -target x86_64-apple-macos12.0 -framework Cocoa src/main.swift -o "$STAGE_DIR/${EXEC_NAME}_x86_64"
  lipo -create "$STAGE_DIR/${EXEC_NAME}_arm64" "$STAGE_DIR/${EXEC_NAME}_x86_64" -output "$MACOS_DIR/$EXEC_NAME"
  echo "  -> 已生成 Universal Binary (arm64 + x86_64):"
  lipo -info "$MACOS_DIR/$EXEC_NAME"
fi
chmod +x "$MACOS_DIR/$EXEC_NAME"

echo "[3/5] 组装 .app 包与资源..."
cp Info.plist "$CONTENTS_DIR/Info.plist"
for f in "${REQUIRED_ASSETS[@]}"; do
  cp "$f" "$RES_DIR/assets/"
done

if command -v xattr >/dev/null 2>&1; then
  xattr -cr "$STAGE_APP"
fi

echo "[4/5] 签名并校验..."
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$STAGE_APP"
  codesign --verify --deep --strict "$STAGE_APP"
fi

echo "[5/5] 打包并发布到 dist/..."
ditto -c -k --sequesterRsrc --keepParent "$STAGE_APP" "$STAGE_ZIP"

rm -rf "$DIST_DIR/$APP_NAME" "$DIST_DIR/naiwa-file-deleter-macos.zip"
mv "$STAGE_APP" "$DIST_DIR/$APP_NAME"
mv "$STAGE_ZIP" "$DIST_DIR/naiwa-file-deleter-macos.zip"

echo "编译成功:"
echo "  App: $DIST_DIR/$APP_NAME"
echo "  Zip: $DIST_DIR/naiwa-file-deleter-macos.zip"
