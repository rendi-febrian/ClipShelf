#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -swift-version 5 Sources/ClipShelf/ClipboardPanel.swift Sources/ClipShelf/ShareFlow.swift Sources/ClipShelf/ShareLibrary.swift \
    Sources/ClipShelf/GlobalShortcutManager.swift Tests/SharePopover.swift -o build/SharePopoverTest
build/SharePopoverTest
