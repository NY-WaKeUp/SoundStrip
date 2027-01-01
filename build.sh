#!/bin/zsh
set -eu
cd "${0:A:h}"
typeset dest="build/SoundStrip.app"
typeset src="src"
mkdir -p "$dest/Contents/MacOS"
cp "$src/Info.plist" "$dest/Contents/Info.plist"
xcrun swiftc -swift-version 6 -O -target $(uname -m)-apple-macosx14.2 -module-name SoundStrip "$src"/*.swift -o "$dest/Contents/MacOS/SoundStrip"
codesign --force --sign - --timestamp=none "$dest"
codesign --verify --strict "$dest"
