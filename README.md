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

## Build

Requires Xcode and XcodeGen.

The ready-to-open app is `dist/ClipShelf-1.5.app`; a zipped copy is `dist/ClipShelf-1.5-macOS.zip`.

```sh
xcodegen generate
xcodebuild -project ClipShelf.xcodeproj -scheme ClipShelf -configuration Release -derivedDataPath build build
```

The app bundle is created under `build/Build/Products/Release/ClipShelf.app`.

