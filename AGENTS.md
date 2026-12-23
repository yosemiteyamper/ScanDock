# Permanent development requirements

- Support iPhone 4S on 6.1.3 with iOS 6.0 minimum, ARMv7 only. Use Objective-C ARC, UIKit, AVFoundation and the legacy SDK. No Swift, Vision, iOS 7 selectors or remote services. Check selector availability in the actual SDK and verify the Mach-O entry and target after changes.
- Keep the 320 × 480 point portrait interface usable with one hand. Stop camera, torch and transports when inactive. Respect BLE backpressure and keep frame decoding off the main queue.
- Preserve decoded text exactly, including zeroes. Test format filters, duplicate windows, CSV quoting and reconnects. Never simulate a successful scan or connection.
- Require fresh mutual authentication and integrity checks across every transport. Only type with explicit local consent. Do not replay old scans on reconnect. Keep secrets, profiles, provisioning material, SDKs and real scan history out of Git, logs and distributions.
- Keep third-party versions pinned, review licenses and include notices. Rebuild and test changed components. Update README, CHANGELOG and hardware test status with evidence. Distinguish built binaries, host tests, experimental paths and physical verification.
