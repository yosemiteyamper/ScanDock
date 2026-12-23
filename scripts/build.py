"""Build the real decoder on macOS, or the complete ARMv7 application."""
import concurrent.futures
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess as sp
import sys

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
CACHE = Path(".build")
ZX = CACHE / "zxingify-objc-3.1.0"
ARCHIVE = CACHE / "ZXingObjC.tar.gz"
DIGEST = "c953c4aa818a8ab17d6a7d2dc286336f2215da5c1a1890d2ef638e63a4e93f8f"
CC = os.getenv("CC", "clang")


def run(*args):
    sp.run(args, check=True)


def fetch():
    CACHE.mkdir(exist_ok=True)
    if not ARCHIVE.exists():
        run("curl", "-fLSs", "--retry", "3", "-o", ARCHIVE.with_suffix(".tmp"),
            "https://codeload.github.com/zxingify/zxingify-objc/tar.gz/refs/tags/3.1.0")
        ARCHIVE.with_suffix(".tmp").replace(ARCHIVE)
    with ARCHIVE.open("rb") as f:
        digest = hashlib.sha256()
        for block in iter(lambda: f.read(1048576), b""):
            digest.update(block)
    if digest.hexdigest() != DIGEST:
        sys.exit("ZXingObjC checksum mismatch")
    if not (ZX / ".patched-v1").exists():
        run("tar", "-xzf", ARCHIVE, "-C", CACHE)
        # Fix upstream bounds for unichar tables and the promoted varargs parameter.
        for file in ("datamatrix/decoder/ZXDataMatrixDecodedBitStreamParser.m",
                     "common/ZXByteArray.m", "common/ZXByteArray.h"):
            path = ZX / "ZXingObjC" / file
            source = path.read_text().replace("/ sizeof(char)", "/ sizeof(unichar)").replace(
                "initWithBytes:(int8_t)byte1", "initWithBytes:(int)byte1")
            path.write_text("// Modified by ScanDock for bounds and varargs correctness.\n" + source)
        (ZX / ".patched-v1").touch()


def compile_all(mode, flags):
    out = CACHE / mode
    out.mkdir(exist_ok=True)
    folders = [ZX / "ZXingObjC" / d for d in ["core", "common", "oned", "datamatrix", "qrcode"]]
    headers = sorted({str(f.parent) for d in folders for f in d.rglob("*.h")})
    src = sorted(f for d in folders for f in d.rglob("*.m")
                 if "multi" not in f.parts and "encoder" not in f.parts and "Writer" not in f.name)
    ios = Path("ios-app")
    if mode == "host":
        src += [ios / n for n in ("SDDecoder.m", "SDHistory.m", "SDProtocol.m", "SDLink.m", "SDPair.m")]
        src += [Path("tests/native.m")]
    else:
        src += sorted(ios.glob("*.m"))
    opts = ["-include", "Foundation/Foundation.h", "-fobjc-arc", "-std=gnu99", "-O2",
            "-Iios-app", "-Iios-app/vendor/monocypher", "-Werror=unguarded-availability", *["-I" + h for h in headers], *flags]
    marker = out / "options"
    key = repr((CC, opts, sp.check_output([CC, "--version"])))
    if not marker.exists() or marker.read_text() != key:
        for obj in out.glob("*.o"):
            obj.unlink()
        marker.write_text(key)
    changed = max([Path(__file__).stat().st_mtime] + [p.stat().st_mtime for p in ios.glob("*.h")])

    def compile_file(f):
        obj = out / (f.stem + ".o")
        if not obj.exists() or obj.stat().st_mtime < max(f.stat().st_mtime, changed):
            warnings = ["-Wall", "-Wextra", "-Wno-unused-parameter"] if ZX not in f.parents else ["-Wno-deprecated-declarations", "-Wno-gnu-folding-constant"]
            run(CC, *opts, *warnings, "-c", f, "-o", obj)
        return obj

    assert len({f.stem for f in src}) == len(src)
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        objects = list(pool.map(compile_file, src))
    mono = out / "monocypher.o"
    run(CC, *flags, "-std=gnu99", "-O2", "-c", ios / "vendor/monocypher/monocypher.c", "-o", mono)
    return objects + [mono]


def host():
    objects = compile_all("host", ["-Wno-deprecated-declarations", "-Wno-enum-compare"])
    exe = CACHE / "native"
    run(CC, *objects, "-framework", "Foundation", "-framework", "CoreGraphics",
        "-framework", "ImageIO", "-framework", "Security", "-framework", "QuartzCore",
        "-framework", "CoreBluetooth", "-lsqlite3", "-o", exe)
    run(exe, ZX / "ZXingObjCTests/Resources/blackbox")


def device():
    sdk = Path(os.environ["SDK"]).resolve()
    linker = Path(os.environ["LD64"]).resolve()
    version = plistlib.loads((sdk / "SDKSettings.plist").read_bytes())["Version"]
    if version not in ("6.0", "6.1") or "iphoneos" not in sdk.name.lower():
        sys.exit("Set SDK to an original iPhoneOS6.x.sdk")
    rt = Path(sp.check_output([CC, "-print-resource-dir"], text=True).strip()) / "lib/darwin/libclang_rt.ios.a"
    run("lipo", rt, "-verify_arch", "armv7")
    objects = compile_all("armv7", ["-target", "armv7-apple-ios6.0", "-mthumb", "-isysroot", str(sdk)])
    app = CACHE / "Payload/ScanDock.app"
    if app.exists():
        shutil.rmtree(app)
    app.mkdir(parents=True)
    for path in [Path("ios-app/Info.plist"), *Path("assets").glob("*.png"), Path("assets/scan-success.wav"),
                 Path("assets/scan-failure.wav"),
                 ZX / "COPYING", ZX / "NOTICE", Path("LICENSE"), Path("ios-app/vendor/monocypher/LICENCE.md")]:
        (app / path.name).write_bytes(path.read_bytes())
    frameworks = "UIKit MediaPlayer Foundation AVFoundation QuartzCore CoreGraphics CoreFoundation CoreMedia CoreVideo AudioToolbox Security CoreBluetooth"
    run(linker, "-arch", "armv7", "-syslibroot", sdk, "-iphoneos_version_min", "6.0", "-sdk_version", version,
        "-dead_strip", "-S", "-x", "-o", app / "ScanDock", *objects,
        *[a for fw in frameworks.split() for a in ("-framework", fw)], "-lsqlite3", "-lobjc", "-lSystem", rt)
    run(os.getenv("LDID", "ldid"), "-S", "-Iapp.scandock.legacy", app)
    run(sys.executable, "scripts/package_ios.py", app)


if __name__ == "__main__":
    fetch()
    {"host": host, "ios": device, "fetch": lambda: None}[sys.argv[1]]()
