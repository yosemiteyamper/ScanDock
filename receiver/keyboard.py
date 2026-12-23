"""Native text input. Never pass decoded data through a command interpreter."""
import ctypes as c
import os
import subprocess
import sys
import unicodedata


def safe(text):
    return (0 < len(text) <= 1024 and not text.lstrip().startswith(("=", "+", "-", "@"))
            and all(unicodedata.category(ch) not in {"Cc", "Cf", "Cs", "Zl", "Zp"} for ch in text))


def windows(text, suffix):
    from ctypes import wintypes as w

    class Key(c.Structure):
        _fields_ = [("vk", w.WORD), ("scan", w.WORD), ("flags", w.DWORD),
                    ("time", w.DWORD), ("extra", c.c_size_t)]

    class Mouse(c.Structure):
        _fields_ = [("x", w.LONG), ("y", w.LONG), ("data", w.DWORD), ("flags", w.DWORD),
                    ("time", w.DWORD), ("extra", c.c_size_t)]

    class Event(c.Union):
        _fields_ = [("keyboard", Key), ("mouse", Mouse)]

    class Input(c.Structure):
        _fields_ = [("type", w.DWORD), ("event", Event)]

    user = c.WinDLL("user32", use_last_error=True)
    if any(user.GetAsyncKeyState(vk) & 0x8000 for vk in (16, 17, 18, 91, 92)):
        raise RuntimeError("Release modifiers")
    events = []
    units = text.encode("utf-16-le")
    keys = [(0, int.from_bytes(units[i:i+2], "little"), 4) for i in range(0, len(units), 2)]
    if suffix != "none":
        keys.append((13 if suffix == "enter" else 9, 0, 0))
    for vk, scan, flags in keys:
        for up in (0, 2):
            events.append(Input(1, Event(keyboard=Key(vk, scan, flags | up, 0, 0))))
    array = (Input * len(events))(*events)
    if user.SendInput(len(array), array, c.sizeof(Input)) != len(array):
        raise OSError("SendInput denied or incomplete")


def mac(text, suffix):
    import Quartz as q
    if not q.CGPreflightPostEventAccess():
        raise PermissionError("Grant ScanDock Receiver Accessibility access")
    mask = (q.kCGEventFlagMaskCommand | q.kCGEventFlagMaskControl |
            q.kCGEventFlagMaskAlternate | q.kCGEventFlagMaskShift)
    if q.CGEventSourceFlagsState(q.kCGEventSourceStateCombinedSessionState) & mask:
        raise RuntimeError("Release modifiers")
    for ch in text + {"none": "", "enter": "\r", "tab": "\t"}[suffix]:
        code = {"\r": 36, "\t": 48}.get(ch, 0)
        for down in (True, False):
            event = q.CGEventCreateKeyboardEvent(None, code, down)
            q.CGEventSetFlags(event, 0)
            if not code:
                q.CGEventKeyboardSetUnicodeString(event, len(ch.encode("utf-16-le")) // 2, ch)
            q.CGEventPost(q.kCGHIDEventTap, event)


def linux(text, suffix):
    if os.getenv("XDG_SESSION_TYPE") == "wayland" or not os.getenv("DISPLAY"):
        raise RuntimeError("Select an X11 session")
    subprocess.run(["xdotool", "type", "--delay", "2", "--", text], check=True, timeout=10)
    if suffix != "none":
        subprocess.run(["xdotool", "key", "Return" if suffix == "enter" else "Tab"], check=True, timeout=3)


def type_scan(text, suffix):
    if suffix not in {"enter", "tab", "none"} or not safe(text):
        raise ValueError("Unsafe keyboard text")
    {"win32": windows, "darwin": mac, "linux": linux}[sys.platform](text, suffix)
