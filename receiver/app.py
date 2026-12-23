import os
import queue
import time
import sys
import tkinter as tk
from tkinter import ttk, messagebox
from receiver import __version__, integration
from receiver.store import Store, data_dir
from receiver.transports import Worker


class Receiver:
    def __init__(self, root, path, smoke=False):
        self.root, self.events = root, queue.Queue()
        self.store = Store(path, self.post)
        self.worker = self.icon = self.dialog = None
        root.title(f"ScanDock Receiver {__version__}")
        root.minsize(720, 510)
        root.geometry("800x570")
        root.protocol("WM_DELETE_WINDOW", self.quit)
        header = tk.Frame(root, bg="#122b3d", padx=22, pady=17)
        header.pack(fill="x")
        mark = tk.Canvas(header, width=48, height=42, bg="#122b3d", highlightthickness=0)
        mark.pack(side="left", padx=(0, 15))
        for x, width in [(3,4),(10,2),(16,7),(26,4),(34,2),(40,5)]:
            mark.create_rectangle(x, 4, x+width, 38, fill="#ffffff", outline="")
        mark.create_line(0, 21, 48, 21, fill="#ff5c46", width=3)
        tk.Label(header, text="ScanDock Receiver", font=("Helvetica", 20, "bold"),
                 fg="white", bg="#122b3d").pack(side="left")
        self.badge = tk.Label(header, text="History only", font=("Helvetica", 12, "bold"),
                              bg="#23455c", fg="#d5ebf5", padx=12, pady=6)
        self.badge.pack(side="right")
        body = ttk.Frame(root, padding=(20, 12))
        body.pack(fill="both", expand=True)
        body.columnconfigure(0, weight=1)
        body.rowconfigure(5, weight=1)
        links = ttk.Frame(body)
        links.grid(row=0, column=0, sticky="ew")
        self.mode = tk.StringVar(value=self.store.settings["mode"])
        ttk.Label(links, text="Connection").pack(side="left")
        chooser = ttk.Combobox(links, state="readonly", textvariable=self.mode, width=12,
                               values=("USB","Wi-Fi","Bluetooth","iproxy","Offline"))
        chooser.pack(side="left", padx=10)
        chooser.bind("<<ComboboxSelected>>", self.apply)
        ttk.Button(links, text="Reconnect", command=self.apply).pack(side="left")
        ttk.Button(links, text="Pair iPhone…", command=self.pair).pack(side="right")
        self.status = tk.StringVar(value="Starting…")
        ttk.Label(body, textvariable=self.status, wraplength=660).grid(row=1, column=0, sticky="w", pady=9)
        box = ttk.LabelFrame(body, text=" Keyboard output ", padding=10)
        box.grid(row=2, column=0, sticky="ew", pady=(1, 10))
        self.prefix = tk.StringVar(value=self.store.settings["prefix"])
        self.suffix = tk.StringVar(value=self.store.settings["suffix"])
        ttk.Label(box, text="Prefix").pack(side="left")
        ttk.Entry(box, textvariable=self.prefix, width=13).pack(side="left", padx=(6,15))
        ttk.Label(box, text="Suffix").pack(side="left")
        ttk.Combobox(box, textvariable=self.suffix, values=("phone","enter","tab","none"),
                     state="readonly", width=8).pack(side="left", padx=6)
        ttk.Button(box, text="Save", command=self.apply).pack(side="left")
        self.arm = ttk.Button(box, text="Enable typing", command=self.toggle)
        self.arm.pack(side="right")
        for variable in (self.prefix, self.suffix):
            variable.trace_add("write", self.disarm)
        ttk.Label(body, text="Recent scans", font=("Helvetica", 14, "bold")).grid(row=4, column=0, sticky="w", pady=(5,7))
        history = ttk.Frame(body)
        history.grid(row=5, column=0, sticky="nsew")
        self.table = ttk.Treeview(history, columns=("Time","Scanner","Format","Value","Output"),
                                  show="headings", height=7, selectmode="browse")
        for name, width in zip(self.table["columns"], (90,95,100,260,90)):
            self.table.heading(name, text=name, anchor="w")
            self.table.column(name, width=width, stretch=name=="Value", minwidth=55)
        scroll = ttk.Scrollbar(history, orient="vertical", command=self.table.yview)
        self.table.configure(yscrollcommand=scroll.set)
        scroll.pack(side="right", fill="y")
        self.table.pack(side="left", expand=True, fill="both")
        for record in reversed(self.store.recent()):
            self.row(record)
        footer = ttk.Frame(body)
        footer.grid(row=6, column=0, sticky="ew", pady=(12,0))
        self.login = tk.BooleanVar(value=False if smoke else integration.startup())
        ttk.Checkbutton(footer, text="Open at login", variable=self.login, command=self.startup).pack(side="left")
        ttk.Button(footer, text="Quit", command=self.quit).pack(side="right")
        if not smoke:
            try:
                self.icon = integration.tray(self.post)
                ttk.Button(footer, text="Hide to menu" if sys.platform == "darwin" else "Hide to tray",
                           command=root.withdraw).pack(side="right", padx=6)
            except Exception:
                ttk.Label(footer, text="Tray unavailable").pack(side="right")
            self.connect()
        root.after(100, self.drain)

    def post(self, kind, value):
        self.events.put((kind, value))

    def row(self, record):
        stamp, device, sym, text, result = record
        shown = "".join(c if c.isprintable() else " " for c in text)
        self.table.insert("", 0, values=(stamp[11:19], device[:8], sym, shown, result))
        if len(self.table.get_children()) > 200:
            self.table.delete(self.table.get_children()[-1])

    def drain(self):
        for _ in range(50):
            try:
                kind, data = self.events.get_nowait()
            except queue.Empty:
                break
            if kind == "worker":
                worker, kind, data = data
                if worker is not self.worker:
                    continue
                if self.dialog and kind == "pair-code":
                    self.code.set(data)
                    self.match.config(state="normal")
                if self.dialog and kind in ("paired", "pair-failed"):
                    self.close_dialog()
                    if kind == "pair-failed":
                        self.connect()
                        messagebox.showwarning("Pair iPhone", data)
                    else:
                        self.status.set(data)
            if kind == "quit":
                self.quit()
                return
            if kind == "show":
                self.root.deiconify()
                self.root.lift()
            if kind == "error":
                self.disarm()
                messagebox.showwarning("Keyboard output", data)
            if kind == "scan":
                self.row(data)
            if kind == "status":
                self.status.set(data)
        if self.dialog:
            seconds = max(0, int(self.worker.expires - time.monotonic() + 0.99))
            self.remaining.set(f"{seconds} s   •   {self.status.get()}")
        self.root.after(100, self.drain)

    def startup(self):
        try:
            integration.startup(self.login.get())
        except OSError as error:
            self.login.set(False)
            messagebox.showerror("Open at login", str(error))

    def disarm(self, *_):
        with self.store.lock:
            self.store.armed = False
        self.arm.config(text="Enable typing")
        self.badge.config(text="History only", bg="#23455c")

    def connect(self, pairing=False):
        if self.worker:
            self.worker.stop()
        self.status.set("Connecting…")
        def notify(kind, data):
            self.post("worker", (worker, kind, data))
        worker = Worker(self.store, notify, pairing)
        self.worker = worker
        worker.start()

    def apply(self, *_):
        self.disarm()
        self.store.save(mode=self.mode.get(), prefix=self.prefix.get(), suffix=self.suffix.get())
        self.connect()

    def toggle(self):
        if self.store.armed:
            self.disarm()
            return
        if not messagebox.askokcancel("Enable keyboard input",
            "Authenticated scans will type in the focused application, including after reconnect. "
            "Enter may submit forms. Focus the intended field before scanning."):
            return
        self.store.save(prefix=self.prefix.get(), suffix=self.suffix.get())
        self.store.armed = True
        self.arm.config(text="Stop typing")
        self.badge.config(text="Typing enabled", bg="#096849")

    def close_dialog(self):
        self.dialog.destroy()
        self.dialog = None

    def cancel_pair(self):
        self.worker.stop()
        self.close_dialog()
        self.connect()

    def confirm_pair(self):
        self.worker.approve(self.code.get())
        self.match.config(state="disabled")
        self.status.set("Waiting for confirmation on iPhone…")

    def pair(self):
        if self.mode.get() == "Offline":
            messagebox.showinfo("Pair iPhone", "Select USB, Wi-Fi or Bluetooth first.")
            return
        self.disarm()
        self.dialog = box = tk.Toplevel(self.root)
        box.title("Pair iPhone")
        box.transient(self.root)
        box.protocol("WM_DELETE_WINDOW", self.cancel_pair)
        box.grab_set()
        mode = "USB" if self.mode.get() == "iproxy" else self.mode.get()
        ttk.Label(box, text=f"On iPhone, select Connection → {mode} → Pair receiver.",
                  padding=(20, 15)).pack()
        self.code = tk.StringVar(value="— — — — — —")
        self.remaining = tk.StringVar(value="Waiting for iPhone…")
        ttk.Label(box, textvariable=self.code, font=("Courier", 30, "bold"), padding=8).pack()
        ttk.Label(box, text="Only confirm if all six digits match on both screens.\n"
                  "A new pairing replaces the previous one.", justify="center", padding=8).pack()
        ttk.Label(box, textvariable=self.remaining, wraplength=420, padding=8).pack()
        ttk.Button(box, text="Cancel", command=self.cancel_pair).pack(side="left", padx=16, pady=15)
        self.match = ttk.Button(box, text="Match", state="disabled", command=self.confirm_pair)
        self.match.pack(side="right", padx=16, pady=15)
        self.connect(pairing=True)

    def quit(self):
        self.disarm()
        if self.worker:
            self.worker.stop()
        if self.icon and hasattr(self.icon, "stop"):
            self.icon.stop()
        with self.store.lock:
            self.store.db.close()
        self.root.destroy()


def main():
    if "--version" in sys.argv:
        print(__version__)
        return
    import tempfile
    if os.name == "posix":
        os.umask(0o077)
    smoke = "--smoke-test" in sys.argv
    root = tk.Tk()
    if smoke:
        from pathlib import Path
        root.withdraw()
        with tempfile.TemporaryDirectory() as d:
            view = Receiver(root, Path(d), True)
            root.update()
            assert view.badge["text"] == "History only"
            from receiver.pairing import Pairing
            assert Pairing().start.startswith(b"PAIR1 ")
            view.quit()
    else:
        Receiver(root, data_dir())
        root.mainloop()


if __name__ == "__main__":
    main()
