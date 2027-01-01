#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
typeset -a sources=(src/*.swift)
xcrun swiftc -swift-version 6 ${sources:#src/main.swift} tests/main.swift -o build/PanelTests
cd build
./PanelTests
