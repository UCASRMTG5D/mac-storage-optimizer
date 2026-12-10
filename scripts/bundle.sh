#!/bin/bash
# 构建 release 并组装成可双击的 .app
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/MacTidy.app"
swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/MacTidy "$APP/Contents/MacOS/MacTidy"
cp MacTidy.entitlements "$APP/Contents/Resources/MacTidy.entitlements"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>MacTidy</string>
    <key>CFBundleDisplayName</key><string>MacTidy</string>
    <key>CFBundleIdentifier</key><string>dev.rmt.mactidy</string>
    <key>CFBundleVersion</key><string>0.3.0</string>
    <key>CFBundleShortVersionString</key><string>0.3.0</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleExecutable</key><string>MacTidy</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
    <key>NSDesktopFolderUsageDescription</key><string>MacTidy 需要读取「桌面」以统计大文件与重复文件。</string>
    <key>NSDocumentsFolderUsageDescription</key><string>MacTidy 需要读取「文稿」以统计大文件与重复文件。</string>
    <key>NSDownloadsFolderUsageDescription</key><string>MacTidy 需要读取「下载」以统计大文件与重复文件。</string>
    <key>NSRemovableVolumesUsageDescription</key><string>MacTidy 需要读取外置磁盘以统计存储占用。</string>
    <key>NSPhotoLibraryUsageDescription</key><string>MacTidy 读取照片图库的缓存体积与资产统计，不会修改或删除任何原始照片。</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - --entitlements MacTidy.entitlements "$APP" 2>/dev/null || \
  codesign --force --deep --sign - "$APP"
echo "已生成 $APP"
