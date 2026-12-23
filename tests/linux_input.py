"""Run exclusively in an isolated CI Xvfb display, never against a user's desktop."""
import os
import tkinter as tk
from receiver.keyboard import type_scan

if os.getenv("GITHUB_ACTIONS") != "true" or os.getenv("SCANDOCK_XVFB") != "isolated":
    raise SystemExit("This keyboard test requires an isolated CI display")

root = tk.Tk()
first, second = tk.Entry(root), tk.Entry(root)
first.pack()
second.pack()
root.update()
first.focus_force()
root.update()
assert root.focus_get() == first
hit = []
second.bind("<Return>", lambda e: hit.append(second.get()))
type_scan("INV-000123", "tab")
root.update()
assert first.get() == "INV-000123", first.get()
assert root.focus_get() == second
type_scan("007", "none")
root.update()
assert second.get() == "007" and not hit
type_scan("8", "enter")
root.update()
assert hit == ["0078"], hit
root.destroy()
print("X11 input into real focused entries passed, including Tab, none and Enter")
