# Building ScanDock

## Toolchain used for the release

The device build ran on an Apple Silicon Mac with Apple Clang 21.0.0, an ARMv7 slice in libclang_rt.ios.a, Xcode 4.6.3's ld64-136 with its matching libLTO, the iPhoneOS 6.1 device SDK, Python 3.14 and bundle-capable ldid 2.1.5-procursus7. The legacy x86_64 linker ran with Rosetta. The old IDE does not have to launch. Its linker and matching libraries must remain together.

Obtain the original Xcode 4.6.3 disk image through [Apple Developer downloads](https://developer.apple.com/download/all/) under the appropriate Apple license. Keep it and any copied SDK outside source control. The build does not download Apple files. Mount it read-only on a Mac with command line tools. Check the printed mount point.

```sh
hdiutil attach -readonly -nobrowse "/path/to/Xcode_4.6.3.dmg"
export DEV="/Volumes/Xcode/Xcode.app/Contents/Developer"
export SDK="$DEV/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS6.1.sdk"
export LD64="$DEV/Toolchains/XcodeDefault.xctoolchain/usr/bin/ld"
export LDID="/absolute/path/to/ldid"
clang --version
clang -print-targets
lipo -info "$(clang -print-resource-dir)/lib/darwin/libclang_rt.ios.a"
"$LD64" -v
python3 scripts/build.py fetch
python3 scripts/build.py host
python3 -m venv .build/host-env
.build/host-env/bin/python -m pip install cryptography==51.0.1
.build/host-env/bin/python -m unittest discover -s tests -v
bash scripts/build-ios.sh
```

With the default mount point, the shell script locates ldid on PATH or in a local Legacy-iOS-Kit checkout. Set CC to another ARMv7-capable Apple Clang if needed. The script checks the SDK and compiler runtime and links with the specified legacy linker. Ensure the linker reports armv7. Modern versions of Xcode and ld vary in 32-bit support. A missing ARM target, missing compiler runtime or incompatible linker is a build failure. Do not raise the deployment target to fix it.

The fetch step requires internet once. To work offline place the exact ZXingObjC 3.1.0 source tarball at `.build/ZXingObjC.tar.gz` before building. SHA-256 must equal `c953c4aa818a8ab17d6a7d2dc286336f2215da5c1a1890d2ef638e63a4e93f8f`. The app and packaged receivers operate offline. To rebuild with a different SDK or compiler, start with a clean checkout and reuse only that verified tarball. For optional artwork regeneration run `clang -fobjc-arc -framework Cocoa scripts/art.m -o .build/art && .build/art`. Runtime resources are already checked in.

## Scanner tones

The two WAV files are generated from scratch by [scripts/generate_sounds.py](../scripts/generate_sounds.py). Run `python3 scripts/generate_sounds.py` from the repository root to regenerate them. No recordings or external audio tools are needed. The test suite checks the committed bytes against the generator. Packaging verifies the contents of both files.

## Output and verification

The build places the bundle in `.build/Payload/ScanDock.app`. It runs ldid on the whole bundle, checks the ARMv7 Mach-O CPU, iOS deployment version, Thumb entry, lazy linker sections, code page hashes, sealed resources and IPA integrity. The two packages in `dist` use the same executable. The DEB uses iphoneos-arm, USTAR and gzip for legacy dpkg. Build steps are repeatable. Tool timestamps, linker UUIDs and platform package versions can change file hashes.

```sh
file .build/Payload/ScanDock.app/ScanDock
otool -l .build/Payload/ScanDock.app/ScanDock | grep -A4 -E 'LC_MAIN|LC_VERSION_MIN_IPHONEOS'
unzip -t dist/ScanDock.ipa
ar -p dist/ScanDock.deb control.tar.gz | tar -xzO
ar -p dist/ScanDock.deb data.tar.gz | tar -tzf -
```

The desktop packages build on each destination OS. Follow the [Windows](../desktop-windows/README.md), [macOS](../desktop-macos/README.md) or [Linux](../desktop-linux/README.md) instructions. Python dependencies for packaging are separate from the phone SDK. Build inside a clean virtual environment.

## Automation

- Host tests run on GitHub macOS runners. They compile the actual Objective-C decoder, storage, protocol and transport code. The loopback tests need ports 48320 and 48321 free.
- Receiver packages run on changes to Receiver, its build or workflow, or manual dispatch. The Linux runner also types into two real Tk entry fields under an isolated Xvfb server. The workflows upload only the named artifacts.
- Legacy ARMv7 is manual and restricted to main in a private repository. Use a private, trusted checkout for this workflow. Provide a trusted private macOS runner labelled `scandock-ios6` with SDK, LD64 and LDID in the runner service environment, Python 3.11+ and the described tools. No such hosted runner is assumed. The local device build was executed separately. Do not run untrusted pull requests on that machine or upload any SDK, configuration secrets or signing identities.

## Release assembly

Place all five artifacts from the same source revision (or an identical component tree) in dist. Run `python3 scripts/verify_release.py` from the repository root with Python 3.11+. This compares the app payload and modes between IPA and DEB, checks desktop archive structure and produces dist/SHA256SUMS.txt. Verify extracted macOS code separately using codesign. To validate a downloaded set on macOS, run `shasum -a 256 -c SHA256SUMS.txt` from the download directory.
