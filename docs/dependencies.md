# Dependencies and notices

The original ScanDock source is under the [MIT license](../LICENSE). The following components retain their own licenses. The checks below identify licenses from the pinned source or package metadata. They are not a complete redistribution audit.

| Component | Purpose and license handling |
|---|---|
| [ZXingObjC 3.1.0](https://github.com/zxingify/zxingify-objc/tree/3.1.0) | Apache-2.0. The source archive is checksum pinned. The build copies COPYING and NOTICE into both iPhone packages. ScanDock marks its local changes to Data Matrix unichar bounds and the byte-array varargs parameter. Reader modules only. Test images remain in the local build cache. |
| [Monocypher 4.0.2](https://monocypher.org/download/monocypher-4.0.2.tar.gz) | X25519 on ARMv7. Unmodified C, header and LICENCE.md in ios-app/vendor/monocypher. Archive SHA-256 `38d07179738c0c90677dba3ceb7a7b8496bcfea758ba1a53e803fed30ae0879c`. BSD-2-Clause option. The app includes the license. |
| [cryptography 51.0.1](https://cryptography.io/en/stable/hazmat/primitives/asymmetric/x25519/) | X25519 and HKDF on desktop. Wheel metadata reports Apache-2.0 OR BSD-3-Clause. License files are collected for packaging, also for cffi (MIT-0) and pycparser (BSD-3-Clause) when installed. |
| Apple frameworks, CommonCrypto and SQLite | Linked from iOS 6 system libraries. No Apple SDK, framework binaries or compiler tools shipped separately. |
| [Bleak](https://github.com/hbldh/bleak) and PyObjC | MIT, from installed package metadata. BLE on the receiver and macOS native calls. Windows uses WinRT bindings and Linux uses dbus-fast. |
| [pystray](https://github.com/moses-palmer/pystray) and Pillow | pystray 0.19.5 declares LGPLv3. Pillow declares MIT-CMU. Windows and Linux tray support. Pillow also converts the build icon. The receiver uses unmodified packages. Source and build scripts allow rebuilding with replacement modules. |
| Python, Tcl/Tk, [PyInstaller](https://pyinstaller.org/en/stable/license.html) | Python uses the PSF license, Tcl/Tk uses permissive licenses. PyInstaller declares GPLv2 or later with its bundling exception. The build collects available dependency license texts from wheel metadata into notices. |
| [libusbmuxd](https://github.com/libimobiledevice/libusbmuxd), [libimobiledevice](https://github.com/libimobiledevice/libimobiledevice), xdotool and ldid | External tools or services, not redistributed inside these packages. The receiver implements its own plist client. iproxy is optional. xdotool is required for Linux keyboard output. ldid is used only for local device packaging. |

The primary desktop pins are in [requirements.txt](../receiver/requirements.txt). Transitive dependencies are selected by platform and Python version. Review bundled licenses and exact transitive versions before broader distribution. No signing certificates or real pairing keys belong in this repository.
