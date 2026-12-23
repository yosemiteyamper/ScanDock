# Verification and remaining work

## Verification evidence • 23 December 2026

| Area | Verified | Still open |
|---|---|---|
| Device build | Apple Clang produced 32-bit ARMv7 objects. Xcode 4.6.3 ld64-136 linked against SDK 6.1, minimum 6.0. Inspected linked frameworks, SHA-1 and SHA-256 code pages, Thumb entry, sealed resources and archive contents. The 0.1.0 IPA installed and the upgrade to 1.0.0 (build 2) completed. The iPhone app registry confirmed both versions in sequence. | DEB installation, launch, native layout and runtime behavior on 6.1.3. |
| Decoder | The macOS host compiled the same reader and matched text and symbology against at least one upstream image for each of ten types. Tests supply padded rows and also disable every format. | Real camera, focus, distance, lighting, thermal and sustained throughput tests. |
| History | Reopened a temporary SQLite database, retained leading zeros, exercised cooldown, nonadjacent duplicate suppression, session reset and CSV quotes, commas and newlines. | Physical device storage, file sharing, share sheet and upgrade persistence. |
| Protocol | Authenticated Objective-C to Python over TCP. Tested UTF-8, heartbeat, signed receipts, invalid proofs, changed data, replay, duplicates, unsafe input and output failures. | Independent review and adversarial network testing. |
| Wi-Fi | Phone socket code ran on macOS with a local UDP discovery datagram and manual IP. Forced disconnects and authenticated reconnects succeeded over loopback. | Actual LAN discovery, routing, firewall rules and sleep behavior. |
| USB | Real macOS usbmuxd replied to ListDevices with no attached devices. Tested the phone-side loopback TCP listener and reconnect with the receiver stream handler. | 30-pin link, device selection, mux Connect and iproxy with Wi-Fi off. |
| Bluetooth | Phone GATT service compiled against iOS 6.1. Receiver includes the Bleak central implementation. | Experimental. No paired BLE radios, MTU, notification queue or reconnect test. |
| Receiver | Windows x64, Apple Silicon macOS and Linux x86-64 packages started in automated smoke tests. Local Mac bundle verified and started after extraction. Created and removed the native Mac status item. | Windows and macOS focused input, startup registration, tray interactions and Bluetooth authorization. |
| Keyboard | Linux X11 under Xvfb typed a zero-padded value into a real Tk entry, advanced to a second field with Tab, left the cursor in place for None and triggered Return for Enter. | Physical layouts, Excel, browsers, Odoo, Shopify and inventory software. No Wayland typing support. |

CI evidence includes cross-language and reconnect tests and three desktop builds with X11 input. CI smoke tests are limited to window construction and initial state. The preview desktop binaries used the Receiver source from e217b55 and the preview phone packages included the transport changes in b9b2ae9. Version 1.0.0 is packaged separately from the release source.

## Physical acceptance checklist

An iPhone 4S running iOS 6.1.3 (10B329) was connected for the 1.0.0 upgrade. Installation and runtime checks are tracked separately. A compatible iPhone 4S, data cable, active jailbreak and local installer are required for the checks below. Use test records and a disposable inventory dataset. Record the device model, OS build, package hash, desktop OS, receiver version and actual observations for each run.

- [x] Verify device product type iPhone4,1 and iOS 6.1.3 and confirm IPA installation through the device registry.
- [ ] Check icon, cold start, all five tabs, labels, keyboard dismissal and scrolling at 320 × 480 points. Repeat with the other package after backing up history.
- [ ] With all networking off, scan known labels in all ten formats. Compare every character with the source. Include leading zeros, a UPC-A with EAN-13 enabled and disabled, a zero-prefixed EAN-13 with UPC-A disabled, QR Unicode and a partially obscured code. Verify small, wide, rotated and poorly lit labels.
- [ ] Verify continuous focus, torch, silent-mode feedback and vibration. Check pause, start, single-shot rearming, repeated A–B–A labels across duplicate intervals, cooldown, session reset and app relaunch. Confirm that backgrounding releases capture and the torch.
- [ ] Export all sessions, import CSV as text, compare row counts, UTC stamps and values. Test low storage and an interrupted export. Record memory warnings, battery change, temperature and scan latency over at least 30 minutes.
- [ ] Pair using a deliberately incorrect key and verify no keyboard input. Replace the key, check scanner ID and confirm History only. Test USB with Wi-Fi and Bluetooth off. Unplug during a scan, reconnect and reconcile receipts without automatic replay.
- [ ] Test discovery and manual LAN IPv4, restart Receiver, interrupt Wi-Fi and verify reconnection. Repeat on BLE alone with long, fragmented scans and a radio power cycle. Check that unauthenticated centrals receive no data.
- [ ] On Windows 10, Windows 11, macOS and Linux X11 test text fields in a browser and an inventory application. Test Enter, Tab, None and prefix with leading zeros. Check Excel text columns and Odoo and Shopify sandbox flows. Verify that controls and formula-like text stay in history. Confirm disabling typing, tray restore, login startup, quit and restart with typing off.

## Roadmap

The repository, device build, native screens, decoder, local history, desktop application and three transport implementations are in 1.0.0. The next milestone is the hardware checklist above, followed by fixes based on observed failures and independent review of transport security. Complete device acceptance before operational deployment. Volume-button triggering, jailbreak HID and Apple-provisioned distribution remain outside this build.
