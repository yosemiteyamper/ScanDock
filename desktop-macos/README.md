# macOS • Apple Silicon

Unzip **ScanDock-Receiver-macOS.zip**. Move **ScanDock Receiver.app** to a stable location before enabling Open at login. The local Apple Silicon release is ad-hoc signed. It has no Developer ID signature or notarization. Verify the archive hash and use the local source build if your organization blocks unsigned downloads.

Grant Accessibility to the receiver in System Settings → Privacy & Security for keyboard output. Restart after granting permission. Allow Bluetooth or Local Network access when using those methods. Cable mode uses the native usbmuxd service. The menu bar item **▥ SD** restores the window. The optional login agent is stored in `~/Library/LaunchAgents/app.scandock.receiver.plist`. Turn it off before moving the app. Settings, key and SQLite history are under `~/Library/Application Support/ScanDock`.

Build on the Mac that will run Receiver with Python 3.13 or 3.14 and Tk. Run from the repository root, preferably outside a cloud-synced directory.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r receiver/requirements.txt
.venv/bin/python scripts/package_receiver.py
codesign --verify --deep --strict "dist/ScanDock Receiver.app"
```

Run from source with `.venv/bin/python -m receiver.app`. For Bluetooth use the packaged app with its usage description. For general distribution a maintainer must sign nested executable code with a valid Developer ID, enable the hardened runtime with suitable entitlements, notarize and staple the exported app. No identity or account is bundled.
