# Windows 10 and 11 • x64

Run **ScanDock-Receiver-Windows.exe** as the logged-in user. The release has no Authenticode signature. Match the file hash before using it. Install Apple Devices or the Apple Mobile Device Service for USB. For Wi-Fi allow inbound TCP 48320 only on the private network. Bluetooth requires a BLE-capable adapter.

Use the tray icon to restore the window. Open at login uses the current user's Run registry key. Settings, the receiver secret and SQLite history are in `%LOCALAPPDATA%\ScanDock`. Protect the account and do not share that folder.

The keyboard backend sends [Unicode SendInput events](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-sendinput) and a separate Enter or Tab. Windows may block input to an elevated process. Run the target program at the same privilege level. Release modifier keys before scanning.

Build from the repository root in PowerShell with Python 3.13 x64 and Tk installed.

```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r receiver/requirements.txt
.\.venv\Scripts\python.exe scripts/package_receiver.py
```

Run directly from source with `.\.venv\Scripts\python.exe -m receiver.app`. Open at login requires the packaged build.
