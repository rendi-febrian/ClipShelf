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

## Manage public links

Click **Salin link** on a shared row to reuse the same URL. **Detail** shows when public access ends in your local time zone, or that the link has no expiry. **Stop share** and **Ya, hentikan** delete the share from the live service, including its PNG if present. Copies already saved by recipients and backups may remain.

**Link saya** lists links created on this Mac since version 1.6. It stays available after history is cleared or an item rolls out of the 80-entry list. A link copied from another device or created by an earlier version can be checked and copied from its URL row, but its public URL alone does not authorize revocation.

For older links without a revocation token, [contact Rendi](mailto:rendifebrian441@gmail.com?subject=ClipShelf%20legacy%20link) without sending the full link or clipboard content. Removal requires independent ownership verification.

## Privacy and telemetry

ClipShelf does not send usage analytics, crash reports or clipboard history to the developer. Sharing is optional. macOS diagnostic reporting is controlled separately by your system settings.

- **On your Mac.** [ClipboardStore](Sources/ClipShelf/ClipboardStore.swift) keeps up to 80 text or image entries, timestamps and source app names in `~/Library/Application Support/ClipShelf/history.json`. The file has no additional app-level encryption. Pause capture before copying secrets. The password manager exclusion list covers only some apps. Clearing local history does not revoke uploaded links.
- **When you share.** After confirmation, [ShareClient](Sources/ClipShelf/ShareClient.swift) sends the selected text or PNG and its expiration setting to `https://clip.akali.id`. HTTPS protects the upload. The service encrypts text and images at rest with a separate key per share. The server can read active shares. The service uses the source IP for rate limiting. Infrastructure logs may record request metadata.
- **Who can read it.** Anyone with the link can read the content without signing in. Choose 1, 7 or 30 days, or no expiry. Expiration stops access through the link. Recipients may keep copies. The service deletes the per-share key on revocation and omits these keys from database snapshots. Encrypted service backups are removed at the daily cleanup after seven days. Never share passwords, tokens or sensitive images.
- **Link controls.** [ShareLibrary](Sources/ClipShelf/ShareLibrary.swift) saves item IDs, public link IDs, timestamps and separate revocation tokens in `~/Library/Application Support/ClipShelf/shares.json` with owner-only file permissions (0600) and no additional encryption. Protect this file and its backups. Deleting it loses control of existing links. The server stores a hash of the token. The app sends the token only when stopping a share, never in the public URL. Checking an unrecognized ClipShelf URL via **Detail** or **Salin link** sends its ID to clip.akali.id. There is no background scan of your clipboard against the service.
- **Permissions.** macOS may request clipboard access and permission to send the paste shortcut. If auto-paste is unavailable, press **⌘V** after copying. [ShareFlow](Sources/ClipShelf/ShareFlow.swift) copies a completed link only if the clipboard has not changed since confirmation.

## Install

[Download ClipShelf 1.6 for macOS](https://github.com/rendi-febrian/ClipShelf/releases/download/v1.6/ClipShelf-1.6-macOS.dmg) (macOS 14 or later, Apple Silicon and Intel). Quit ClipShelf, open the disk image, and drag ClipShelf into Applications. This build is ad-hoc signed and has not been notarized by Apple. macOS may warn you when opening it.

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
