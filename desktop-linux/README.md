# Linux • x86-64, X11

Use a modern glibc distribution and an X11 login. CI builds on Ubuntu 22.04. Install xdotool for text input, usbmuxd for cable mode and BlueZ with an accessible D-Bus service for BLE. A desktop with an X11 tray is required for the tray icon. On desktops without a tray, use normal window minimization.

```sh
sudo apt install xdotool usbmuxd bluez
unzip ScanDock-Receiver-Linux.zip
chmod +x ScanDock-Receiver-Linux
./ScanDock-Receiver-Linux
```

Wayland keyboard injection is disabled. Signs of keyboard-layout limitations can include incorrect punctuation or non-ASCII input. Verify the target field before operational use. The setting Open at login writes an XDG autostart entry. Settings, key and history are under `$XDG_DATA_HOME/scandock` or `~/.local/share/scandock`. Keep the folder private.

Build from the repository root with Python 3.13, venv, Tk, xvfb and xauth installed.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r receiver/requirements.txt
.venv/bin/python scripts/package_receiver.py
```

Start from source with `.venv/bin/python -m receiver.app`.
