# Install and pair

## Choose one iPhone package

Back up existing scan history before replacing an installation. The IPA and DEB share identifier `app.scandock.legacy`. Install one at a time. A different install method can change the application container. Keep a copy of the CSV separately.

**Jailbroken IPA.** The IPA uses ldid pseudo-signing with legacy SHA-1 and SHA-256 code directories. An iOS 6-compatible jailbreak setup that accepts locally signed apps, such as a compatible AppSync installation, is required. Connect the phone, unlock it, establish trust where prompted and use the local IPA installer that works with that device. With recent libimobiledevice tools, first verify `ideviceinfo -k ProductVersion`, then use `ideviceinstaller install dist/ScanDock.ipa`. Older versions use `ideviceinstaller -i dist/ScanDock.ipa`. Check the installed tool's help. A stock iPhone will reject this build.

**Jailbroken DEB.** Transfer ScanDock.deb to the device using a trusted local file manager or authenticated USB file transfer. From an administrative terminal on the phone, in the directory containing the package, run the following.

```sh
dpkg -i ScanDock.deb
uicache
```

The bundle goes to `/Applications/ScanDock.app`. Use a respring if icon caching requires it. This package is designed for classic rootful iOS 6 jailbreaks. After launching, verify that Library and Documents storage works. An app installed outside a normal application container may not appear in USB file sharing. Use the share sheet or copy the generated CSV directly. To remove the DEB after exporting data, run `dpkg -r app.scandock.legacy` and refresh the icon cache.

**Apple signing.** For an Apple-provisioned installation use a valid certificate and device provisioning profile accepted by iOS 6. Work on a private copy of the built app. Register a matching bundle ID and the phone UDID, embed the profile as embedded.mobileprovision, check that the entitlements match the profile and replace the ad-hoc signature with an iOS 6-compatible Apple signature including SHA-1. Verify the signed app before zipping Payload. A compatible legacy Xcode signing host may be needed. No Apple signing identity, compatible profile or stock-device installation was verified. Never commit signing material.

## First connection

1. Use 1.0.2 on both devices. A paired 1.0.1 Receiver is also compatible. Close the older Receiver, including its tray icon. Choose the same method on both devices. Keep the phone on **Connection** and Receiver on **History only**. Previously paired installations can reconnect directly.
2. On the computer click **Pair iPhone…** and on the phone tap **Pair receiver**. Check all six digits including leading zeros. Choose **Match** on each device within 90 seconds only if both agree. Cancel mismatches. Successful pairing replaces the previous key. Wait for **authenticated** and verify the scanner ID against **About**. If the last confirmation was interrupted, repeat pairing. **Test and reconnect** restarts the selected method.
3. Scan a known label. The phone retains it in History. Receiver should show the identical value and **stored**. Offline scans are never sent later automatically.
4. Choose prefix and suffix. **phone** follows the scanner's Enter, Tab or None setting. Click **Save**, then **Enable typing** and confirm. Focus an empty text field in a harmless application. Scan again after the duplicate interval. Confirm the value and the cursor position before moving to operational data.
5. For Excel, format the destination column as Text before typing. For Odoo, Shopify and web forms, check focus and avoid Enter on forms that submit automatically. Stop typing when switching workstations or using a sensitive application.

| Method | Configuration and troubleshooting |
|---|---|
| USB | Use a working data cable and select USB on both sides. No Wi-Fi is required. Check the Apple device service or Linux usbmuxd. The receiver queries only USB devices. If direct mux access fails, run `iproxy -s 127.0.0.1 48320:48320` and choose **iproxy** on Receiver while the phone remains on **USB**. Use `-u UDID` for one specific device. |
| Wi-Fi | Use the same trusted subnet. Leave the phone address blank for UDP discovery. Pairing discovery is public. Reconnect discovery is signed. If broadcast is filtered, enter the computer's LAN IPv4 address. Allow inbound TCP 48320 on the desktop and UDP 48321 on the phone. Guest isolation can block both methods. |
| Bluetooth | Enable BLE on both devices, grant permissions and choose Bluetooth. The phone advertises its service while active. Pair through the app. No Bluetooth keyboard appears in system settings. If discovery stalls, check adapter support and restart both connections. |

## Volume trigger

Switch on **Settings → Volume trigger**. This switches off Continuous. Return to Scanner and frame the label. Press volume up or down once, or tap **Scan once**. The live preview stays open while idle. The app stops looking after one accepted scan or five seconds. Tap during the window to cancel. A blocked duplicate will not count. Set **Block repeats** and **Cooldown** to Off for deliberate immediate repeats. Enabling Continuous turns the trigger off.

Only Scanner listens in the foreground. The app observes media volume steps and requests the previous level after a step. Set an intermediate media volume first. At a limit, use the opposite button. A held key can repeat, and other volume changes may trigger a scan. If the phone controls ringer volume instead, use the screen button. Test in History only before enabling keyboard input.

## Scan sounds

Use **Settings → Sound** to control both cues. **Vibration** works independently. Take the phone out of silent mode and use an audible media volume to check playback. The success cue follows a local save, even without a Receiver. Check the receipt on screen to know whether typing succeeded. The failure cue follows an expired five-second trigger window or a camera or save error. A rejected duplicate alone stays silent. If no other scan is accepted in the same window, the attempt expires normally. A manual cancel, switching tabs or locking the phone ends the attempt quietly.

## Storage and diagnostics

The phone stores the key in Keychain when available. Jailbreak profiles without Keychain access use a protected local file excluded from backups. Protect both devices. Receiver keeps the key and plaintext history in its per-user application data folder. Replacing the receiver key requires pairing again.

**Reset** on Scanner starts a new session and clears timing filters. It keeps past scans. History shows the latest 500 and exports all records to Documents/ScanDock.csv with UTC times. The desktop displays 200 recent records and retains the SQLite database. The phone never stores camera frames. Neither history is automatically purged. The CSV keeps raw values, including formula-like input. Import the file as text instead of opening untrusted CSV directly.

If a scan is visible on the phone with no confirmation, verify Receiver history before scanning again. **Typed** means a keyboard API call succeeded. It cannot certify the field received a value. **Input blocked** indicates a control character, potential spreadsheet formula or length policy. **Typing failed** disarms the receiver. Check permissions, desktop session and keyboard modifiers.
