# Verification and remaining work

## Verification evidence • 23 December 2026

| Area | Verified | Still open |
|---|---|---|
| Device build | Apple Clang produced 32-bit ARMv7 objects. Xcode 4.6.3 ld64-136 linked against SDK 6.1, minimum 6.0. Inspected linked frameworks, SHA-1 and SHA-256 code pages, Thumb entry, sealed resources and archive contents. The 0.1.0 IPA installed and the upgrade to 1.0.0 (build 2) completed. The 1.0.1 IPA also upgraded successfully. The device registry reported 1.0.1 (build 3), then 1.0.2 (build 4) after the sound update. | DEB installation, launch, native layout and runtime behavior on 6.1.3. |
| Decoder | The macOS host compiled the same reader and matched text and symbology against at least one upstream image for each of ten types. Tests supply padded rows and also disable every format. | Real camera, focus, distance, lighting, thermal and sustained throughput tests. |
| Scan sounds | In 1.0.2 build 5 the two packaged WAV files match the original tone generator. Mac AVAudioPlayer opened both extracted files. Tests check 44.1 kHz mono PCM, initial signal, peak and durations of 0.190 s and 0.280 s. | Physical iPhone speaker, silent switch, interruption, repeated scans and audio route changes. |
| Trigger | Native host checks for one accepted result per window, held-button debounce, expiry and rejection of stale queued frames. Verified MediaPlayer linkage and compiled against the original SDK. | The actual volume buttons, audio routes, on-screen volume indicator and one-handed use on a 4S. |
| History | Reopened a temporary SQLite database, retained leading zeros, exercised cooldown, nonadjacent duplicate suppression, session reset and CSV quotes, commas and newlines. | Physical device storage, file sharing, share sheet and upgrade persistence. |
| Protocol | The actual desktop pairing dialog and compiled phone protocol compared six digits over loopback, confirmed a new key and stored 00042 with typing off. A mismatched approval did not replace the key. Authenticated Objective-C to Python over TCP. Tested UTF-8, heartbeat, signed receipts, invalid proofs, changed data, replay, duplicates, unsafe input and output failures. | Independent review and adversarial network testing. |
| Wi-Fi | Phone socket code ran on macOS with a local UDP discovery datagram and manual IP. Forced disconnects and authenticated reconnects succeeded over loopback. | Actual LAN discovery, routing, firewall rules and sleep behavior. |
| USB | Real macOS usbmuxd replied to ListDevices with one physical USB device attached during 1.0.1 verification. Tested the phone-side loopback TCP listener and reconnect with the receiver stream handler. | 30-pin link, device selection, mux Connect and iproxy with Wi-Fi off. |
| Bluetooth | Phone GATT service compiled against iOS 6.1. Tested mode checking and fragmented readiness parsing. Windows now refreshes services and checks notifications. A phone timeout with Windows Receiver 1.0.0 was reported. | Experimental. Recheck the reported timeout on actual Windows BLE hardware, including MTU, notification queue and reconnect behavior. |
| Receiver | Windows x64, Apple Silicon macOS and Linux x86-64 packages started in automated smoke tests. Local Mac bundle verified and started after extraction. Created and removed the native Mac status item. | Windows and macOS focused input, startup registration, tray interactions and Bluetooth authorization. |
| Keyboard | Linux X11 under Xvfb typed a zero-padded value into a real Tk entry, advanced to a second field with Tab, left the cursor in place for None and triggered Return for Enter. | Physical layouts, Excel, browsers, Odoo, Shopify and inventory software. No Wayland typing support. |

The 1.0.1 implementation passed the native and desktop checks. CI smoke tests construct the Receiver window, check the initial keyboard state and initialize the pairing primitive. The separate local Tk test drove the comparison and receipt flow over loopback. The installed IPA had SHA-256 `47554d142840a3acd80dd89d1cfb0a8bdaf99fa18487168d4c66cddf19cb4ffd`.

Version 1.0.2 build 5 passed ten host tests, including the offline audio test. The ARMv7 IPA and DEB were built with the iOS 6.1 SDK. Check the [release manifest](https://github.com/yosemiteyamper/ScanDock/releases/download/v1.0.2/SHA256SUMS.txt) for package digests. Build 5 has not yet been verified on a physical device.

## Physical acceptance checklist

An iPhone 4S running iOS 6.1.3 (10B329) was connected for the 1.0.0, 1.0.1 and 1.0.2 build 4 upgrades. Installation and runtime checks are tracked separately. A compatible iPhone 4S, data cable, active jailbreak and local installer are required for the checks below. Use test records and a disposable inventory dataset. Record the device model, OS build, package hash, desktop OS, receiver version and actual observations for each run.

- [x] Verify device product type iPhone4,1 and iOS 6.1.3 and confirm IPA installation through the device registry.
- [ ] Check icon, cold start, all five tabs, labels, keyboard dismissal and scrolling at 320 × 480 points. Repeat with the other package after backing up history.
- [ ] With all networking off, scan known labels in all ten formats. Compare every character with the source. Include leading zeros, a UPC-A with EAN-13 enabled and disabled, a zero-prefixed EAN-13 with UPC-A disabled, QR Unicode and a partially obscured code. Verify small, wide, rotated and poorly lit labels.
- [ ] Verify continuous focus, torch, silent-mode feedback and vibration. Check pause, start, single-shot rearming, repeated A–B–A labels across duplicate intervals, cooldown, session reset and app relaunch. Confirm that backgrounding releases capture and the torch.
- [ ] Export all sessions, import CSV as text, compare row counts, UTC stamps and values. Test low storage and an interrupted export. Record memory warnings, battery change, temperature and scan latency over at least 30 minutes.
- [ ] In Offline mode, test the success sound at save time and the failure sound after an expired trigger. Check prompt restart on two fast scans, no cue on manual cancel, independent vibration and silent playback with Sound off. Make sure a sound never initiates another scan.
- [ ] Turn on Volume trigger at mid-volume. Check no idle scan, one saved barcode for each deliberate + or − press, no repeat while held, five-second cancellation, tap fallback, min/max volume, headset changes, tab switch and sleep. Verify user volume before and after.
- [ ] Cancel pairing, let a second attempt expire, and check that no credentials change or input occurs. Compare a fresh six-digit code on both screens, check scanner ID and confirm History only. Test USB with Wi-Fi and Bluetooth off. Unplug during a scan, reconnect and reconcile receipts without automatic replay.
- [ ] Test discovery and manual LAN IPv4, restart Receiver, interrupt Wi-Fi and verify reconnection. Repeat on BLE alone with long, fragmented scans and a radio power cycle. Check that unauthenticated centrals receive no data.
- [ ] On Windows 10, Windows 11, macOS and Linux X11 test text fields in a browser and an inventory application. Test Enter, Tab, None and prefix with leading zeros. Check Excel text columns and Odoo and Shopify sandbox flows. Verify that controls and formula-like text stay in history. Confirm disabling typing, tray restore, login startup, quit and restart with typing off.

## Roadmap

The repository, device build, native screens, decoder, local history, desktop application and three transport implementations are in 1.0.2. The next milestone is the hardware checklist above, followed by fixes based on observed failures and independent review of transport security. Complete device acceptance before operational deployment. Jailbreak HID and Apple-provisioned distribution remain outside this build.
