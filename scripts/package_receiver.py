"""Run on the intended desktop operating system inside a clean virtualenv."""
from importlib.metadata import distributions
from pathlib import Path
import os
import plistlib
import subprocess as sp
import sys
import zipfile

os.chdir(Path(__file__).resolve().parents[1])
sys.path.insert(0, str(Path.cwd()))
from receiver import __version__
metadata = plistlib.loads(Path("ios-app/Info.plist").read_bytes())
if metadata["CFBundleShortVersionString"] != __version__:
    raise SystemExit("Receiver and iPhone release versions differ")
build = metadata["CFBundleVersion"]
work = Path(".build/freeze").resolve()
out = Path("dist").resolve()
work.mkdir(exist_ok=True, parents=True)
out.mkdir(exist_ok=True)
notices = work / "notices"
notices.mkdir(exist_ok=True)
(notices / "ScanDock.txt").write_bytes(Path("LICENSE").read_bytes())
for d in distributions():
    name = d.metadata["Name"]
    for f in d.files or []:
        if f.name.lower().startswith(("license", "copying", "notice")) and ".dist-info" in str(f):
            (notices / (name + "-" + f.name)).write_bytes(d.locate_file(f).read_bytes())

def run(*args, **kwargs):
    sp.run(args, check=True, **kwargs)

mac = sys.platform == "darwin"
win = sys.platform == "win32"
name = "ScanDock Receiver" if mac else "ScanDock-Receiver-" + ("Windows" if win else "Linux")
opts = ["--name", name, "--windowed", "--paths", ".", "--specpath", work,
        "--add-data", f"{notices}{os.pathsep}notices", "--collect-submodules", "bleak",
        "--copy-metadata", "bleak"]
if mac:
    opts += ["--osx-bundle-identifier", "app.scandock.receiver", "--icon", Path("assets/Icon@2x.png").resolve()]
else:
    opts += ["--onefile", "--hidden-import", "pystray._win32" if win else "pystray._xorg"]
    if win:
        numbers = tuple(map(int, __version__.split("."))) + (int(build),)
        version_file = work / "version.txt"
        version_file.write_text(f"""VSVersionInfo(
          ffi=FixedFileInfo(filevers={numbers}, prodvers={numbers}, mask=63, flags=0,
                            OS=262148, fileType=1, subtype=0, date=(0, 0)),
          kids=[StringFileInfo([StringTable('040904b0', [
                    StringStruct('FileDescription', 'ScanDock Receiver'),
                    StringStruct('FileVersion', '{__version__}'),
                    StringStruct('ProductName', 'ScanDock Receiver'),
                    StringStruct('ProductVersion', '{__version__}')])]),
                VarFileInfo([VarStruct('Translation', [1033, 1200])])])""", encoding="utf-8")
        opts += ["--version-file", version_file, "--collect-submodules", "winrt", "--icon", Path("assets/Icon@2x.png").resolve()]
    else:
        opts += ["--collect-submodules", "dbus_fast"]
run(sys.executable, "-m", "PyInstaller.utils.cliutils.makespec", *opts, Path("receiver/app.py").resolve())
spec = work / (name + ".spec")
if mac:
    info = {"NSBluetoothAlwaysUsageDescription": "Connect to your ScanDock iPhone scanner.",
            "NSBluetoothPeripheralUsageDescription": "Connect to your ScanDock iPhone scanner.",
            "NSLocalNetworkUsageDescription": "Discover and connect to ScanDock on this LAN.",
            "CFBundleShortVersionString": __version__, "CFBundleVersion": build}
    spec.write_text(spec.read_text().rstrip()[:-1]
                    + "    info_plist=" + repr(info) + ",\n)\n")
run(sys.executable, "-m", "PyInstaller", "-y", "--distpath", out, "--workpath", work, spec)
if mac:
    app = out / (name + ".app")
    # Finder or cloud-sync metadata can invalidate a freshly assembled bundle.
    for attr in ("com.apple.FinderInfo", "com.apple.ResourceFork"):
        sp.run(["xattr", "-rd", attr, app], stderr=sp.DEVNULL)
    run("codesign", "--force", "--deep", "--sign", "-", app)
    run("codesign", "--verify", "--deep", "--strict", app)
    run(app / "Contents/MacOS" / name, "--smoke-test", timeout=45)
    run("ditto", "-c", "-k", "--keepParent", app, out / "ScanDock-Receiver-macOS.zip")
elif win:
    run(out / (name + ".exe"), "--smoke-test", timeout=45)
else:
    run("xvfb-run", "-a", out / name, "--smoke-test", timeout=45)
    with zipfile.ZipFile(out / (name + ".zip"), "w", zipfile.ZIP_DEFLATED) as z:
        z.write(out / name, name)
