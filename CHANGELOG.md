# Development log

## 0.1.0 · Engineering preview · 2026-12-23
- Started ScanDock from the original ScanRelay repository. Selected an ARMv7-only Objective-C target, ZXingObjC 3.1.0, Core Bluetooth peripheral mode and USB forwarding.
- Compiled the decoder for ARMv7 using the iPhoneOS 6.1 device SDK. Passed macOS image tests for all ten formats including Data Matrix. Patched upstream unichar bounds and a varargs declaration in the isolated build tree.
