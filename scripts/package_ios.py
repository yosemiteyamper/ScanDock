"""Pack only signed application resources, with old dpkg-compatible USTAR and gzip."""
import gzip
import hashlib
import io
from pathlib import Path
import plistlib
import struct
import sys
import tarfile
import zipfile


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify_binary(buf):
    magic, cpu, subtype, filetype, count = struct.unpack_from("<5I", buf)
    require((magic,cpu,subtype,filetype) == (0xfeedface,12,9,2), "Expected an ARMv7 executable")
    pos = 28
    sections = {}
    entry = signature = version = None
    for _ in range(count):
        cmd, size = struct.unpack_from("<II", buf, pos)
        if cmd == 1:  # LC_SEGMENT
            for i in range(struct.unpack_from("<I", buf, pos+48)[0]):
                section = pos+56+68*i
                name = buf[section:section+16].split(b"\0")[0]
                length, offset = struct.unpack_from("<II", buf, section+36)
                sections[name] = range(offset,offset+length)
        elif cmd == 0x80000028:
            entry, = struct.unpack_from("<Q", buf, pos+8)
        elif cmd == 0x25:
            version, sdk = struct.unpack_from("<II", buf, pos+8)
            require(sdk in (0x60000,0x60100), "Not built using SDK 6.x")
        elif cmd == 0x1d:
            signature, = struct.unpack_from("<I", buf, pos+8)
        pos += size
    require(version == 0x60000, "Minimum deployment version must be 6.0")
    require(entry and entry & 1 and entry-1 in sections[b"__text"], "Missing ARM Thumb entry")
    require(sections.get(b"__stub_helper") and sections.get(b"__lazy_symbol"), "Check legacy linker")
    require(signature, "Missing code signature")
    magic, size, n = struct.unpack_from(">III", buf, signature)
    require(magic == 0xfade0cc0 and signature+size <= len(buf), "Invalid signature envelope")
    sha1 = False
    for i in range(n):
        kind, offset = struct.unpack_from(">II",buf,signature+12+8*i)
        if kind != 0 and not (0x1000 <= kind < 0x1006):
            continue
        cd = signature+offset
        marker, size, ver, flags, hashes, ident, special, pages, limit = struct.unpack_from(">9I",buf,cd)
        width, algo, platform, power = struct.unpack_from(">4B",buf,cd+36)
        require(marker == 0xfade0c02 and limit == signature, "Invalid code directory")
        digest = {1:hashlib.sha1, 2:hashlib.sha256}[algo]
        sha1 |= algo == 1
        block = 1 << power
        require(pages == (limit+block-1)//block, "Invalid signed page count")
        for j in range(pages):
            expected = digest(buf[j*block:min((j+1)*block,limit)]).digest()
            start = cd+hashes+j*width
            require(buf[start:start+width] == expected, "Code page hash mismatch")
    require(sha1, "iOS 6 requires a SHA-1 CodeDirectory")
    print(f"ARMv7, iOS 6.0, Thumb entry {entry}, verified signature pages")


def archive(files):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream,mode="w",format=tarfile.USTAR_FORMAT) as tar:
        for name, (payload, mode) in sorted(files.items()):
            info = tarfile.TarInfo(name)
            info.size, info.mode = len(payload), mode
            info.uname = info.gname = "root"
            tar.addfile(info, io.BytesIO(payload))
    return gzip.compress(stream.getvalue(),mtime=0)


def deb(files, version):
    control = f"""Package: app.scandock.legacy
Name: ScanDock
Version: {version}-2
Architecture: iphoneos-arm
Maintainer: ScanDock contributors
Section: Utilities
Depends: firmware (>= 6.0)
Description: Offline barcode scanner for iPhone 4S
"""
    index = archive({"./control": (control.encode(), 0o644)})
    payload = archive({"./Applications/ScanDock.app/"+name: data for name,data in files.items()})
    result = bytearray(b"!<arch>\n")
    for name,data in [("debian-binary",b"2.0\n"),("control.tar.gz",index),("data.tar.gz",payload)]:
        result.extend(f"{name:16}{0:<12}{0:<6}{0:<6}{'100644':8}{len(data):<10}\x60\n".encode())
        result.extend(data)
        if len(data)%2:
            result.extend(b"\n")
    return result


def pack(app):
    out = Path("dist")
    out.mkdir(exist_ok=True)
    files = {f.relative_to(app).as_posix():(f.read_bytes(),0o755 if f.name=="ScanDock" else 0o644)
             for f in sorted(app.rglob("*")) if f.is_file() and not f.name.startswith(".")}
    plist = plistlib.loads(files["Info.plist"][0])
    require(plist["MinimumOSVersion"]=="6.0", "Info.plist deployment target")
    require(plist["CFBundleIdentifier"]=="app.scandock.legacy", "Wrong bundle identifier")
    for cue in ("scan-success.wav", "scan-failure.wav"):
        require(files[cue][0] == (Path("assets") / cue).read_bytes(), "Wrong sound: " + cue)
    require("scan.wav" not in files, "Old beep still bundled")
    verify_binary(files["ScanDock"][0])
    resources = plistlib.loads(files["_CodeSignature/CodeResources"][0])
    for name in files:
        if name in ("ScanDock","Info.plist","_CodeSignature/CodeResources"):
            continue
        item = resources["files"].get(name)
        digest = item["hash"] if isinstance(item,dict) else item
        require(digest == hashlib.sha1(files[name][0]).digest(), "Invalid seal on "+name)
    ipa = out / "ScanDock.ipa"
    with zipfile.ZipFile(ipa,"w") as z:
        for name,(data,mode) in files.items():
            f = zipfile.ZipInfo("Payload/ScanDock.app/"+name)
            f.external_attr = (0o100000|mode)<<16
            z.writestr(f,data,zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(ipa) as z:
        require(z.testzip() is None, "IPA CRC failed")
    (out / "ScanDock.deb").write_bytes(deb(files,plist["CFBundleShortVersionString"]))
    print("Verified",len(files),"bundle files and packaged IPA + DEB")


if __name__ == "__main__":
    pack(Path(sys.argv[1]))
