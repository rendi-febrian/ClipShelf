# ClipShelf

Clipboard history for macOS. The app lives in the menu bar and opens with **⌘⇧V** by default. Change the shortcut in Settings.

![ClipShelf logo](ClipShelfLogo.svg)

## Features

- Stores the latest 80 text and image clipboard entries locally.
- Search history, then select an item to copy it back and auto-paste into the app you were using.
- Pause monitoring and clear the history at any time.
- Optional start-at-login setting managed by macOS Login Items.
- Skips clipboard changes made while common password-manager apps are frontmost.
- Share a text entry or image as a link after confirming the upload; choose 1, 7, or 30 days, or keep it active indefinitely.

Clipboard history is stored locally as a JSON file without additional app-level encryption and is not synced. When you explicitly create a share, the selected text or image is uploaded to [ClipShelf Share](https://clip.akali.id/). Anyone with the link can view it until it expires. Do not share passwords or other sensitive content.
macOS may ask for permission to read clipboard contents and to send the paste keystroke. If auto-paste permission is declined, the selected item is still copied; press **⌘V** yourself.

## Install

[Download ClipShelf 1.5.1 for macOS](https://github.com/rendi-febrian/ClipShelf/releases/download/v1.5.1/ClipShelf-1.5.1-macOS.dmg) (macOS 14 or later, Apple Silicon and Intel). Quit ClipShelf, open the disk image, and drag ClipShelf into Applications. This build is ad-hoc signed and has not been notarized by Apple. macOS may warn you when opening it.

Share confirmation, link copying and errors appear inside the menu bar panel. Closing the panel cancels an unconfirmed share. After confirmation, the link is copied automatically even if you close the panel. If you copy something else during the upload, ClipShelf keeps the newer clipboard and shows **Salin link** when you reopen the panel.

## Build

Requires Xcode and XcodeGen.

Run `Tests/run.sh` in a macOS desktop session to exercise the popover with sample data and a simulated upload.

```sh
xcodegen generate
xcodebuild -project ClipShelf.xcodeproj -scheme ClipShelf -configuration Release -derivedDataPath build build
```

The app bundle is created under `build/Build/Products/Release/ClipShelf.app`.


## Package a disk image

Install `dmgbuild` and `Pillow` in a Python virtual environment. Run the following from the repository root after building a universal Release with both `arm64` and `x86_64` architectures.

```sh
mkdir -p dist
dmgbuild -s Packaging/dmg.py -D app=build/Build/Products/Release/ClipShelf.app "ClipShelf" dist/ClipShelf.dmg
hdiutil verify dist/ClipShelf.dmg
```
