"""Desktop integrations are opt-in. No startup changes while building or testing."""
import os
from pathlib import Path
import plistlib
import subprocess
import sys


def startup(enabled=None):
    if not getattr(sys, "frozen", False):
        if enabled:
            raise OSError("Enable login startup from a packaged receiver")
        return False
    exe = str(Path(sys.executable).resolve())
    if sys.platform == "win32":
        import winreg
        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Run") as key:
            if enabled:
                winreg.SetValueEx(key, "ScanDock", 0, winreg.REG_SZ, subprocess.list2cmdline([exe]))
            try:
                if enabled is False:
                    winreg.DeleteValue(key, "ScanDock")
                return bool(winreg.QueryValueEx(key, "ScanDock")[0])
            except FileNotFoundError:
                return False
    if sys.platform == "darwin":
        label = "app.scandock.receiver"
        file = Path.home() / "Library/LaunchAgents" / (label + ".plist")
        payload = plistlib.dumps(dict(Label=label, ProgramArguments=[exe], RunAtLoad=True))
    else:
        file = Path(os.getenv("XDG_CONFIG_HOME", Path.home()/".config")) / "autostart/scandock.desktop"
        command = ''.join(chr(92) + c if c in (chr(92), '"', '$', chr(96)) else c for c in exe).replace('%', '%%')
        payload = f'[Desktop Entry]\nType=Application\nName=ScanDock Receiver\nExec="{command}"\n'.encode()
    if enabled:
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(payload)
    elif enabled is False:
        file.unlink(missing_ok=True)
    return file.exists()


def tray(send):
    if sys.platform == "darwin":
        from AppKit import NSStatusBar, NSVariableStatusItemLength, NSObject
        class ScanDockMenuTarget(NSObject):
            def showReceiver_(self, sender):
                send("show", None)
        target = ScanDockMenuTarget.alloc().init()
        item = NSStatusBar.systemStatusBar().statusItemWithLength_(NSVariableStatusItemLength)
        item.button().setTitle_("▥ SD")
        item.button().setToolTip_("Show ScanDock Receiver")
        item.button().setTarget_(target)
        item.button().setAction_("showReceiver:")
        return item, target
    from PIL import Image, ImageDraw
    import pystray
    image = Image.new("RGB", (64, 64), "#16374a")
    pen = ImageDraw.Draw(image)
    for x, w in [(8,4),(16,2),(22,7),(33,4),(42,2),(49,6)]:
        pen.rectangle((x, 12, x+w, 52), fill="white")
    pen.rectangle((4, 30, 59, 33), fill="#ff4934")
    menu = pystray.Menu(pystray.MenuItem("Show ScanDock", lambda: send("show", None), default=True),
                        pystray.MenuItem("Quit", lambda: send("quit", None)))
    icon = pystray.Icon("ScanDock", image, "ScanDock Receiver", menu)
    icon.run_detached()
    return icon
