# Development log

## 1.0.2 · 2026-12-23
- Replaced the original beep with two original ScanDock tones. Both play offline and respect **Settings → Sound**. Vibration remains independent.
- Success follows a local save. Failure indicates a trigger timeout, camera failure or failed save. Empty frames and manual cancellation stay quiet. A new cue interrupts the previous one.
- Generate the two mono 44.1 kHz 16-bit PCM files with the Python standard library. Added audio asset checks and a package check for both exact files.
- Build 5 (DEB revision 2) replaces the earlier 1.0.2 audio. Recheck the download hash when upgrading. The earlier build 4 installed on an iPhone 4S running iOS 6.1.3. Build 5 and speaker playback still need device tests.
- Updated the Receiver version for distribution. Pairing, Bluetooth and keyboard behavior are unchanged from 1.0.1.

## 1.0.1 · 2026-12-23
- Added six-digit comparison on the phone and Receiver with a 90-second limit, confirmation on both screens and a new shared key. Saved 1.0.0 keys continue to work. A new pairing replaces the previous one and disarms typing.
- Updated Bluetooth startup for an iPhone timeout reported with Windows. Receiver requests fresh services and verifies the notification path before authentication. The phone matches central UUIDs, retains GATT services across normal disconnects and allows more time for Windows. Physical retest pending.
- Added **Settings → Volume trigger** on the phone. Either volume step or an on-screen tap opens one five-second scan window. Saving a scan ends the window immediately. Debounce, duplicate prevention and cooldown remain active.
- Built iPhone 1.0.1 (build 3) against the iOS 6.1 SDK and upgraded a physical iPhone 4S on iOS 6.1.3. The native test executable and Receiver completed pairing and authenticated scan delivery over loopback. Volume buttons and camera require a physical runtime check.

## 1.0.0 · 2026-12-23
- First GitHub release. The ARMv7 IPA and DEB carry version 1.0.0, build 2. The Windows, Linux and macOS receivers show the same release version.
- Added a direct download section and checksum manifest. Release verification compares the mobile package contents and validates the version metadata.
- Confirmed the IPA upgrade from 0.1.0 to 1.0.0 (build 2) on an iPhone 4S running iOS 6.1.3. See [device verification](docs/testing.md) for updated status.

## 0.1.0 · Engineering preview · 2026-12-23
- Started ScanDock from the original ScanRelay repository. Selected an ARMv7-only Objective-C target, ZXingObjC 3.1.0, Core Bluetooth peripheral mode and USB forwarding.
- Compiled the decoder for ARMv7 using the iPhoneOS 6.1 device SDK. Passed macOS image tests for all ten formats including Data Matrix. Patched upstream unichar bounds and a varargs declaration in the isolated build tree.
- Added five UIKit sections, a portrait AVFoundation scanner, selectable formats, single and continuous modes, torch, sound, vibration, session counters, SQLite and CSV export. Verified storage and timing logic on macOS and compiled these sources with the original 6.1 SDK.
- Implemented Receiver with local history, opt-in keyboard output, platform integrations, authenticated sessions, Wi-Fi discovery, usbmuxd and Bluetooth central. Local receiver tests pass for authentication, replay rejection, control filtering, deduplication and TCP. Added a desktop packaging matrix.
- Verified a UTF-8 scan including leading zeros and a heartbeat from the compiled Objective-C protocol to Python Receiver over loopback TCP. Windows and Linux package smoke tests passed. Fixed the macOS icon conversion dependency and verified an ad-hoc signed Apple Silicon app locally.
- Linked the complete ARMv7 app with ld64-136 and SDK 6.1. Added phone-side TCP, UDP discovery, cable listener, BLE service and signed acknowledgements. Packaged a jailbreak IPA and DEB and validated the Mach-O target, Thumb entry, code pages and resource hashes. Added a manual self-hosted iOS workflow.
- Verified signed scan receipts after forced disconnect and reconnect using the phone's actual socket code on macOS, with a loopback discovery datagram, manual IP and device-side USB port. Verified Linux X11 input into real fields under Xvfb. Documented builds, installation and the wire protocol.
