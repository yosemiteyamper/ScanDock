# Windows 10 and 11 • x64

Run **ScanDock-Receiver-Windows.exe** as the logged-in user. The release has no Authenticode signature. Match the file hash before using it. Install Apple Devices or the Apple Mobile Device Service for USB. For Wi-Fi allow inbound TCP 48320 only on the private network. Bluetooth requires a BLE-capable adapter.

### Bluetooth on 1.0.1

Close any older Receiver from its tray menu. Choose **Bluetooth** on both devices. Click **Pair iPhone…** in Receiver, then tap **Pair receiver** on the iPhone. Compare the six digits on the two screens and confirm **Match** twice, once on each. Keep ScanDock open. Windows Bluetooth settings can show a connection while the app is still waiting for notifications. Wait for **authenticated** in Receiver before testing.

If the phone still waits, leave only one Receiver running. Select **Test and reconnect** on the phone and **Reconnect** on Windows. For an unfinished pairing, repeat Pair on both. Record the last stage shown (discovery, GATT service, notifications or authentication), without sharing a code or key. Version 1.0.1 requests [uncached service discovery](https://bleak.readthedocs.io/en/stable/api/args.html#winrt-backend-arguments). A live Windows BLE retest is pending.

### Desktop integration

Use the tray icon to restore the window. Open at login uses the current user's Run registry key. Settings, the receiver secret and SQLite history are in `%LOCALAPPDATA%\ScanDock`. Protect the account and do not share that folder.

The keyboard backend sends [Unicode SendInput events](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-sendinput) and a separate Enter or Tab. Windows may block input to an elevated process. Run the target program at the same privilege level. Release modifier keys before scanning.

Build from the repository root in PowerShell with Python 3.13 x64 and Tk installed.

```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r receiver/requirements.txt
.\.venv\Scripts\python.exe scripts/package_receiver.py
```

Run directly from source with `.\.venv\Scripts\python.exe -m receiver.app`. Open at login requires the packaged build.
