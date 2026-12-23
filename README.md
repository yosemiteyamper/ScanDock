<img src=".github/banner.png" width="100%" alt="ScanDock on a docked iPhone 4S scanning a barcode beside labeled packages and a laptop">

# ScanDock

**Old hardware. New purpose.**

Turn an iPhone 4S running iOS 6.1.3 into a handheld barcode scanner for a computer. The phone recognizes codes locally. ScanDock Receiver can type an authenticated scan into the focused field over a 30-pin USB cable, a local Wi-Fi network or Bluetooth Low Energy.

[![Host tests](https://github.com/yosemiteyamper/ScanDock/actions/workflows/test.yml/badge.svg)](https://github.com/yosemiteyamper/ScanDock/actions/workflows/test.yml)
[![Receiver packages](https://github.com/yosemiteyamper/ScanDock/actions/workflows/receiver.yml/badge.svg)](https://github.com/yosemiteyamper/ScanDock/actions/workflows/receiver.yml)

## [Download ScanDock 1.0.2](https://github.com/yosemiteyamper/ScanDock/releases/tag/v1.0.2)

Choose the IPA or DEB for your iPhone and the receiver for your computer. Click a filename in the package table for a direct download. Compare its SHA-256 digest with the release manifest.

The 32-bit ARMv7 app uses the original iOS 6.1 SDK. Version 1.0.2 build 5 includes original scan tones. Earlier builds installed on an iPhone 4S running iOS 6.1.3. Build 5 still needs a device test. Live camera recognition, cable forwarding and BLE still need physical testing. Check [test coverage](docs/testing.md) before relying on ScanDock for inventory.

## Start scanning

1. Choose **one** iPhone package from the [release area](https://github.com/yosemiteyamper/ScanDock/releases). The IPA requires an installer that accepts jailbreak signatures. The DEB targets classic rootful jailbreaks. Follow the [installation guide](docs/installation.md).
2. Choose USB, Wi-Fi or Bluetooth on both devices. Existing Receiver 1.0.1 installations remain compatible. For local recording only, choose Offline.
3. Choose **Pair iPhone…** on the computer and **Connection → Pair receiver** on the phone. Confirm **Match** on both within 90 seconds only if the six digits agree. Existing 1.0.0 pairings carry over.
4. Scan a label with **History only** enabled. Verify the scanner ID and value. Select a prefix and suffix, enable typing and focus a text field. For Excel, set the column to Text first.

The app never needs internet at runtime. Authentication protects message integrity. Data is **not encrypted** by this protocol. Use a trusted network or the cable. Keyboard input can submit forms. Turn it off when leaving the intended application.

### One scan per press

Enable **Settings → Volume trigger**. Aim in Scanner and press either volume button or tap **Scan once**. The first accepted barcode closes the five-second window. A tap during scanning cancels it. Set media volume away from the endpoints before using this experimental control. See [button limitations](docs/installation.md#volume-trigger).

### Scan sounds

**Settings → Sound** controls both original ScanDock tones. An ascending chime means success and a lower descending tone signals failure. Success means the iPhone saved the scan, including in Offline mode. Check the on-screen receipt separately for delivery. Failure sounds once on a trigger timeout or a camera or storage error. Camera frames without a code, filtered repeats and manual cancellation stay silent. A new scan restarts playback immediately.

## Packages

| File | Target | Setup |
|---|---|---|
| [ScanDock.ipa](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/ScanDock.ipa) | Jailbroken iPhone 4S • iOS 6 • ARMv7 | [IPA and signing](docs/installation.md) |
| [ScanDock.deb](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/ScanDock.deb) | Classic jailbreak • iphoneos-arm | [DEB installation](docs/installation.md) |
| [ScanDock-Receiver-Windows.exe](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/ScanDock-Receiver-Windows.exe) | Windows 10/11 x64 | [Windows](desktop-windows/README.md) |
| [ScanDock-Receiver-macOS.zip](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/ScanDock-Receiver-macOS.zip) | Apple Silicon • ad-hoc signed | [macOS](desktop-macos/README.md) |
| [ScanDock-Receiver-Linux.zip](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/ScanDock-Receiver-Linux.zip) | Linux x86-64 • X11 with xdotool | [Linux](desktop-linux/README.md) |

Desktop builds are also accessible from [GitHub Actions](https://github.com/yosemiteyamper/ScanDock/actions/workflows/receiver.yml). Local builds write to the ignored dist directory. The manual iOS workflow runs only in private repositories with a trusted Mac and licensed tools.

## Features

- Native Objective-C and UIKit with five iOS 6 tabs, rear-camera preview, autofocus, torch, sound and vibration. Single and continuous modes include cooldown, duplicate filtering and session counters.
- EAN-13, EAN-8, UPC-A, UPC-E, Code 128, Code 39, Code 93, ITF, QR Code and Data Matrix. Decoded values stay strings. Disable UPC-A when the same pattern must always be represented as a 13-digit EAN.
- SQLite history and UTF-8 CSV export. Scans are saved locally before transmission. Reconnecting never retypes a backlog.
- Mutual authentication, signed receipts, automatic reconnection and visible status. Receiver provides prefix, Enter, Tab, no suffix or phone preference, recent scans, menu or tray access and optional startup at login.

## Changelog

| Milestone | What changed |
|---|---|
| **1.0.2 • Release** | Added success and failure sounds on iPhone. [SHA-256 manifest](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/SHA256SUMS.txt). |
| **1.0.1 • Release** | Six-digit pairing, Windows Bluetooth startup changes and one-shot volume controls. [SHA-256 manifest](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.1/SHA256SUMS.txt). |
| **1.0.0 • Release** | First published release with iPhone, Windows, macOS and Linux downloads. Includes a [SHA-256 manifest](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.0/SHA256SUMS.txt). |
| 0.1.0 • Verification | Native socket reconnect tests passed for manual IP, discovery and the phone-side USB listener on loopback. Linux X11 typed into real test fields. |
| 0.1.0 • Packaging | Linked and verified the ARMv7 app, packaged the IPA and DEB and built desktop artifacts in CI. |
| 0.1.0 • Connectivity | Added Receiver, keyboard controls, Wi-Fi, usbmuxd, BLE GATT and authenticated scan delivery. |
| 0.1.0 • Scanner | Added the camera pipeline, all ten decoder formats, five tabs, local history and CSV. |
| 0.1.0 • Foundation | Started from ScanRelay, selected the iOS 6 toolchain and pinned ZXingObjC 3.1.0. |

[Full changelog](CHANGELOG.md) · [Build guide](docs/build.md) · [Protocol](protocol/README.md) · [Compatibility research](docs/compatibility.md) · [Dependency notices](docs/dependencies.md) · [Development requirements](AGENTS.md)
