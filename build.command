#!/bin/zsh
set -eu
cd "${0:A:h}"

mode=${1:-build}
if (( $# > 1 )) || [[ "$mode" != build && "$mode" != --check && "$mode" != --dmg ]]; then
    echo "用法  ./build.command [--check | --dmg]" >&2
    exit 2
fi

mkdir -p .build
tmp=$(mktemp -d "$PWD/.build/stage.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
app="$PWD/明度.app"
if [[ "$mode" != build ]]; then
    app="$tmp/image/明度.app"
fi

plutil -lint Resources/Info.plist
# 保留已发布版本的 --check 和 --preview 命令行入口。
swiftc -swift-version 5 -target arm64-apple-macos14.0 -O \
    Sources/MingDu/**/*.swift Tests/MingDuTests/Checks.swift -o "$tmp/MingDu"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
mv -f "$tmp/MingDu" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

if [[ "$mode" == --check ]]; then
    "$app/Contents/MacOS/MingDu" --check
elif [[ "$mode" == --dmg ]]; then
    version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
    name="明度-${version}-arm64.dmg"
    ln -s /Applications "$tmp/image/Applications"
    cp Resources/DMGWindow.dsstore "$tmp/image/.DS_Store"
    hdiutil create -quiet -fs HFS+ -format UDZO -volname "明度 · 拖到右侧安装" \
        -srcfolder "$tmp/image" "$tmp/$name"
    hdiutil verify -quiet "$tmp/$name"
    mkdir -p dist
    mv -f "$tmp/$name" "dist/$name"
    echo "已生成 $PWD/dist/$name"
else
    echo "已生成 $app"
fi
