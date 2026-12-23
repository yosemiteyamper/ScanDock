# ScanDock
**Old hardware. New purpose.**

A native barcode scanner for the iPhone 4S on iOS 6.1.3 and an offline keyboard receiver for Windows, macOS and Linux. The iPhone captures frames and decodes them locally. USB uses the 30-pin cable, Wi-Fi stays on the LAN and Bluetooth uses a custom GATT service.

## Changelog
- **0.1.0 · Engineering preview** — established the ARMv7 build plan, selected the iOS 6-compatible decoder and defined the trust boundary for keyboard input.

Follow the [development log](CHANGELOG.md) and [compatibility notes](docs/compatibility.md). No physical device testing yet.
- **Decoder milestone** — ARMv7 objects compiled against SDK 6.1. Run `python3 scripts/build.py host` on macOS with Clang to verify all ten formats against upstream barcode images. The first run downloads and checksum-verifies ZXingObjC. No camera test is implied.
- **Scanner milestone** — native camera, controls, five tabs and history compiled as ARMv7 objects. Host tests now cover leading zeroes, duplicate windows, persistence and CSV quoting.
- **Receiver milestone** — local TCP, authentication and output-policy tests pass. Start from source with Python 3.13+, Tk, `python -m pip install -r receiver/requirements.txt` and `python -m receiver.app`. Keyboard input starts disabled. Desktop packages are built in [Actions](../../actions/workflows/receiver.yml).
- **Interoperability milestone** — verified the native protocol against Receiver over TCP. Windows and Linux packages passed startup smoke tests in CI. The Apple Silicon app passed local signature and startup checks.
- **Packaging milestone** — local ARMv7 IPA and DEB built with Xcode 4.6.3 SDK and ld64-136. All three desktop CI packages passed startup checks. Physical installation, BLE and cable testing remain open.
- **Reliability milestone** — local reconnect tests and X11 focused-field input passed. See [installation](docs/installation.md), [builds](docs/build.md) and [protocol](protocol/README.md).
