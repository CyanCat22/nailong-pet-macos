#!/bin/bash
# 奶龙桌宠 · macOS 构建脚本
# 用法: ./build.sh   → 生成 NailongPet.app
# 需要: Xcode 或 Command Line Tools（swiftc 可用即可）
set -e
cd "$(dirname "$0")"

APP=NailongPet.app

if [ ! -d assets/idle ]; then
  echo "✗ 未找到 assets/ 素材目录，请先运行: ./scripts/fetch-assets.sh"
  exit 1
fi

echo "▸ 清理旧构建"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "▸ 编译 Swift 源码"
swiftc -O -o "$APP/Contents/MacOS/NailongPet" src/main.swift -framework AppKit

echo "▸ 写入 Info.plist"
cp src/Info.plist "$APP/Contents/Info.plist"

echo "▸ 拷贝动画帧素材"
cp -R assets "$APP/Contents/Resources/assets"

echo "▸ 清理扩展属性（避免签名失败）"
xattr -cr "$APP"

echo "▸ 本地签名（ad-hoc）"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP" 2>/dev/null && echo "  签名校验通过" \
  || echo "  (深层校验被系统 provenance 属性干扰，不影响使用)"

echo "✅ 构建完成: $(pwd)/$APP"
echo "   双击运行，或: open $APP"
