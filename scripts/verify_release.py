"""Cross-check release packages without installing anything on the user’s devices."""
from pathlib import Path
import hashlib
import io
import plistlib
import struct
import tarfile
import zipfile
from package_ios import require, verify_binary

out = Path("dist")
ipa, deb, windows, mac, linux = [out / name for name in (
    "ScanDock.ipa", "ScanDock.deb", "ScanDock-Receiver-Windows.exe",
    "ScanDock-Receiver-macOS.zip", "ScanDock-Receiver-Linux.zip")]


def members(archive):
    with archive.open("rb") as stream:
        require(stream.read(8)==b"!<arch>\n", "Not a Debian archive")
        while header := stream.read(60):
            name = header[:16].strip().rstrip(b"/").decode("ascii")
            length = int(header[48:58].strip())
            require(header[58:] == b"\x60\n", "Bad ar header")
            yield name, stream.read(length)
            stream.read(length % 2)


def unpack(blob):
    with tarfile.open(fileobj=io.BytesIO(blob),mode="r:gz") as tar:
        return {f.name:(tar.extractfile(f).read(),f.mode) for f in tar if f.isfile()}


if __name__ == "__main__":
    metadata = plistlib.loads(Path("ios-app/Info.plist").read_bytes())
    version = metadata["CFBundleShortVersionString"]
    with zipfile.ZipFile(ipa) as z:
        require(z.testzip() is None, "Damaged IPA")
        files = {f.filename.removeprefix("Payload/ScanDock.app/"):(z.read(f),f.external_attr>>16 & 0o777)
                 for f in z.infolist()}
    require(plistlib.loads(files["Info.plist"][0]) == metadata, "Wrong iPhone release")
    require(files["ScanDock"][1]==0o755, "Missing execute bit")
    cues = {n for n in files if n.endswith(".wav")}
    require(cues == {"scan-success.wav", "scan-failure.wav"}, "Incorrect iPhone audio assets")
    for cue in cues:
        require(files[cue][0] == (Path("assets") / cue).read_bytes(), "Mismatched cue " + cue)
    verify_binary(files["ScanDock"][0])
    require(plistlib.loads(files["Info.plist"][0])["MinimumOSVersion"]=="6.0", "Minimum OS changed")
    content = dict(members(deb))
    require(content["debian-binary"] == b"2.0\n", "Invalid DEB")
    require(f"Version: {version}-2".encode() in unpack(content["control.tar.gz"])["./control"][0], "Wrong package version")
    require(b"Architecture: iphoneos-arm" in unpack(content["control.tar.gz"])["./control"][0], "Wrong DEB target")
    require(unpack(content["data.tar.gz"])=={"./Applications/ScanDock.app/"+name:item for name,item in files.items()},
            "DEB and IPA contents or permissions differ")
    with windows.open("rb") as f:
        require(f.read(2)==b"MZ", "Missing Windows executable")
        f.seek(60)
        f.seek(struct.unpack("<I",f.read(4))[0])
        require(f.read(6)==b"PE\0\0\x64\x86", "Expected PE x64")
    with zipfile.ZipFile(linux) as z:
        info = z.getinfo("ScanDock-Receiver-Linux")
        require(z.testzip() is None and (info.external_attr>>16)&0o111 and
                z.open(info).read(6)==b"\x7fELF\x02\x01", "Invalid Linux package")
    with zipfile.ZipFile(mac) as z:
        require(z.testzip() is None, "Damaged macOS ZIP")
        info = plistlib.loads(z.read("ScanDock Receiver.app/Contents/Info.plist"))
        require(info["CFBundleShortVersionString"] == version, "Incorrect macOS version")
        require("NSBluetoothAlwaysUsageDescription" in info, "Bluetooth usage description missing")
        require("ScanDock Receiver.app/Contents/MacOS/ScanDock Receiver" in z.namelist(), "Missing macOS executable")
    with (out / "SHA256SUMS.txt").open("w",encoding="ascii",newline="\n") as checksums:
        for path in (ipa,deb,windows,mac,linux):
            checksums.write(hashlib.sha256(path.read_bytes()).hexdigest()+"  "+path.name+"\n")
    print("IPA and DEB agree. All five artifacts verified.")
