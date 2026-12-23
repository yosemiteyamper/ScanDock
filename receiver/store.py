from datetime import datetime
import json
import os
from pathlib import Path
import secrets
import sqlite3
import sys
import threading
from .keyboard import safe, type_scan


def data_dir():
    if sys.platform == "win32":
        return Path(os.environ["LOCALAPPDATA"]) / "ScanDock"
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support/ScanDock"
    return Path(os.getenv("XDG_DATA_HOME", Path.home() / ".local/share")) / "scandock"


class Store:
    def __init__(self, path, notify, output=type_scan):
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.lock = threading.RLock()
        self.notify = notify
        self.output = output
        self.file = path / "settings.json"
        self.armed = False
        self.settings = dict(mode="USB", prefix="", suffix="phone", key=secrets.token_hex(16))
        if self.file.exists():
            self.settings.update(json.loads(self.file.read_text(encoding="utf-8")))
        else:
            self.save()
        self.db = sqlite3.connect(path / "history.sqlite", check_same_thread=False)
        self.db.execute("CREATE TABLE IF NOT EXISTS scans (id TEXT PRIMARY KEY, stamp TEXT, device TEXT, "
                        "format TEXT, value TEXT, result TEXT)")

    def save(self, **values):
        with self.lock:
            self.armed = False
            settings = {**self.settings, **values}
            temp = self.file.with_suffix(".tmp")
            temp.write_text(json.dumps(settings), encoding="utf-8")
            if os.name == "posix":
                temp.chmod(0o600)
            temp.replace(self.file)
            self.settings = settings

    def recent(self):
        with self.lock:
            return self.db.execute("SELECT stamp,device,format,value,result FROM scans "
                                   "ORDER BY rowid DESC LIMIT 200").fetchall()

    def accept(self, device, scan):
        with self.lock:
            stamp = datetime.now().astimezone().isoformat(timespec="seconds")
            uid = scan["id"].lower()
            with self.db:
                inserted = self.db.execute("INSERT OR IGNORE INTO scans VALUES(?,?,?,?,?,?)",
                    (uid, stamp, device, scan["format"], scan["value"], "stored")).rowcount
            if not inserted:
                return "duplicate"
            result = "stored"
            if self.armed:
                text = self.settings["prefix"] + scan["value"]
                suffix = self.settings["suffix"]
                if not safe(text):
                    result = "blocked"
                else:
                    try:
                        self.output(text, scan["suffix"] if suffix == "phone" else suffix)
                        result = "typed"
                    except Exception as exc:
                        self.armed = False
                        self.notify("error", "Typing stopped • " + str(exc)[:120])
                        result = "failed"
                with self.db:
                    self.db.execute("UPDATE scans SET result=? WHERE id=?", (result, uid))
            self.notify("scan", (stamp, device, scan["format"], scan["value"], result))
            return result
