"""One asyncio worker, one transport, one authenticated scanner at a time."""
import asyncio
import contextlib
import plistlib
import socket
import struct
import sys
import threading
import time
from .pairing import Pairing
from . import __version__
from .protocol import PORT, LIMIT, Session, ProtocolError, sign

SERVICE, TX, RX = [f"638dd10{i}-df36-4b6b-98bb-40f1975cc170" for i in range(3)]


async def mux_request(kind, **fields):
    if sys.platform == "win32":
        reader, writer = await asyncio.open_connection("127.0.0.1", 27015)
    else:
        reader, writer = await asyncio.open_unix_connection("/var/run/usbmuxd")
    try:
        data = plistlib.dumps(dict(MessageType=kind, ProgName="ScanDock", ClientVersionString=f"ScanDock {__version__}",
                                   kLibUSBMuxVersion=3, **fields))
        writer.write(struct.pack("<4I", len(data) + 16, 1, 8, 1) + data)
        await writer.drain()
        length, version, kind, tag = struct.unpack("<4I", await reader.readexactly(16))
        if not (16 < length <= 1048576 and (version, kind, tag) == (1, 8, 1)):
            raise OSError("Invalid usbmuxd response")
        reply = plistlib.loads(await reader.readexactly(length-16))
        return reader, writer, reply
    except BaseException:
        writer.close()
        raise


async def usb_stream():
    _, writer, devices = await mux_request("ListDevices")
    writer.close()
    attached = [d["DeviceID"] for d in devices.get("DeviceList", [])
                if d.get("Properties", {}).get("ConnectionType", "USB") == "USB"]
    if not attached:
        raise OSError("Waiting for a USB iPhone")
    for device in attached:
        r, w, reply = await mux_request("Connect", DeviceID=device, PortNumber=socket.htons(PORT))
        if reply.get("Number") == 0:
            return r, w
        w.close()
    raise OSError("Select USB in ScanDock on the phone")


class Worker:
    def __init__(self, store, notify, pairing=False):
        self.store, self.notify = store, notify
        self.mode = store.settings["mode"]
        self.key = store.settings["key"].encode("ascii")
        self.pairing = pairing
        self.expires = time.monotonic() + 90
        self.code = None
        self.approved = threading.Event()
        self.last_device = None
        self.stopped = threading.Event()
        self.loop = asyncio.new_event_loop()
        self.task = self.loop.create_task(self.run())

    def start(self):
        threading.Thread(target=self.thread, daemon=True).start()

    def thread(self):
        asyncio.set_event_loop(self.loop)
        try:
            self.loop.run_until_complete(self.task)
        except asyncio.CancelledError:
            pass
        finally:
            pending = asyncio.all_tasks(self.loop)
            for task in pending:
                task.cancel()
            if pending:
                self.loop.run_until_complete(asyncio.gather(*pending, return_exceptions=True))
            self.loop.close()

    def approve(self, code):
        if self.pairing and self.code and self.code == code and time.monotonic() < self.expires:
            self.approved.set()

    def expire(self):
        if self.pairing and not self.stopped.is_set():
            self.notify("pair-failed", "Pairing expired. Start again on both devices.")
            self.task.cancel()

    def stop(self):
        self.stopped.set()
        with contextlib.suppress(RuntimeError):
            self.loop.call_soon_threadsafe(self.task.cancel)

    def report(self, text):
        if not self.stopped.is_set():
            self.notify("status", text)

    def receive(self, device, scan):
        with self.store.lock:
            if self.stopped.is_set() or self.store.settings["key"].encode() != self.key:
                raise ProtocolError("Session expired")
            return self.store.accept(device, scan)

    async def pair(self, reader, write):
        pair = Pairing()
        await write(pair.start)
        opening, code = pair.open(await asyncio.wait_for(reader.readline(), 10))
        self.code = code
        await write(opening)
        self.notify("pair-code", code)
        self.report("Compare both codes and confirm on both devices")
        pair.verify(await reader.readline())
        while not self.approved.is_set():
            if reader.at_eof() or self.stopped.is_set() or time.monotonic() >= self.expires:
                raise ProtocolError("Pairing interrupted")
            await asyncio.sleep(.05)
        if self.stopped.is_set() or time.monotonic() >= self.expires:
            raise ProtocolError("Pairing expired")
        await write(b"OK " + sign(pair.key, b"receiver confirmed") + b"\n")
        pair.verify(await asyncio.wait_for(reader.readline(), 10), saved=True)
        with self.store.lock:
            if (self.stopped.is_set() or time.monotonic() >= self.expires or
                    self.key != self.store.settings["key"].encode()):
                raise ProtocolError("Pairing expired")
            self.store.save(key=pair.key.decode())
            self.key = pair.key
            self.pairing = False
            self.code = None
        self.notify("paired", "Paired • authenticating")

    async def exchange(self, reader, write):
        if self.pairing:
            await self.pair(reader, write)
        ble = self.mode == "Bluetooth"
        self.report("Authenticating iPhone…" if not ble else "Bluetooth • authenticating iPhone…")
        session = Session(self.key, self.receive)
        await asyncio.wait_for(write(session.start), 15 if ble else 6)
        while not self.stopped.is_set():
            timeout = (55 if session.device else 30) if ble else (20 if session.device else 8)
            line = await asyncio.wait_for(reader.readline(), timeout=timeout)
            if not line.endswith(b"\n"):
                raise OSError("Disconnected")
            hello = session.device is None
            answer = session.receive(line[:-1])
            await asyncio.wait_for(write(answer), 15 if ble else 6)
            if hello:
                self.report(f"Connected • {session.device[:8]} • authenticated")

    async def stream(self, reader, writer):
        async def write(data):
            writer.write(data)
            await writer.drain()
        try:
            await self.exchange(reader, write)
        finally:
            writer.close()

    async def wifi(self):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
            if sys.platform != "win32":
                listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            listener.bind(("0.0.0.0", PORT))
            listener.listen(3)
            listener.setblocking(False)
            self.report(f"Listening on Wi-Fi • TCP {PORT}")
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as beacon:
                beacon.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
                packet = b"PAIR1 discover" if self.pairing else b"SD1 " + sign(self.key, b"SD1 discover")
                while True:
                    with contextlib.suppress(OSError):
                        beacon.sendto(packet, ("255.255.255.255", PORT+1))
                    try:
                        conn, _ = await asyncio.wait_for(self.loop.sock_accept(listener), 2)
                    except asyncio.TimeoutError:
                        continue
                    reader, writer = await asyncio.open_connection(sock=conn, limit=LIMIT+1)
                    try:
                        await self.stream(reader, writer)
                    except (OSError, ValueError, asyncio.TimeoutError) as e:
                        if self.pairing:
                            raise
                        self.report(str(e)[:80] or "Disconnected • listening")
                    # Reopen the listener to discard queued, stale connections.
                    return

    async def probe(self, reader, write):
        # Wait for the notify path to work before sending a fragmented hello.
        self.report("Bluetooth • checking iPhone notifications…")
        for _ in range(4):
            await asyncio.wait_for(write(b"LINK?\n"), 6)
            try:
                reply = await asyncio.wait_for(reader.readline(), 2.5)
            except asyncio.TimeoutError:
                continue
            if reply == (b"PAIRING\n" if self.pairing else b"READY\n"):
                return
            if reply in (b"READY\n", b"PAIRING\n"):
                raise ProtocolError("Choose Pair on both devices")
            raise ProtocolError("No compatible ScanDock reply")
        raise OSError("Bluetooth connected but no notifications • update both apps to 1.0.1")

    async def bluetooth(self):
        from bleak import BleakClient, BleakScanner
        self.report("Searching for ScanDock over Bluetooth…")
        device = await BleakScanner.find_device_by_filter(
            lambda dev, adv: SERVICE in adv.service_uuids, service_uuids=[SERVICE],
            timeout=4 if self.last_device else 12)
        # A connected Windows peripheral may have stopped advertising.
        device, self.last_device = device or self.last_device, None
        if device is None:
            raise OSError("No ScanDock peripheral found")
        self.report("Bluetooth • opening GATT service…")
        reader = asyncio.StreamReader(limit=LIMIT+1)
        ended = False
        def disconnected(_):
            nonlocal ended
            ended = True
            reader.feed_eof()

        async with BleakClient(device, disconnected_callback=disconnected, timeout=30,
                               winrt={"use_cached_services": False}) as client:
            self.last_device = device
            self.report("Bluetooth connected • enabling notifications…")
            def incoming(_, data):
                if not ended:
                    reader.feed_data(data)

            async def write(data):
                for i in range(0, len(data), 20):
                    await client.write_gatt_char(RX, data[i:i+20], response=True)

            await asyncio.wait_for(client.start_notify(TX, incoming), 15)
            try:
                await self.probe(reader, write)
                await self.exchange(reader, write)
            finally:
                if client.is_connected:
                    with contextlib.suppress(Exception):
                        await asyncio.wait_for(client.stop_notify(TX), 3)

    async def run(self):
        if self.pairing:
            self.loop.call_later(max(0, self.expires - time.monotonic()), self.expire)
        while not self.stopped.is_set():
            try:
                if self.mode == "Wi-Fi":
                    await self.wifi()
                    continue
                if self.mode == "Bluetooth":
                    await self.bluetooth()
                elif self.mode in ("USB", "iproxy"):
                    pair = usb_stream() if self.mode == "USB" else asyncio.open_connection("127.0.0.1", PORT)
                    await self.stream(*await asyncio.wait_for(pair, 6))
                else:
                    self.report("Disconnected")
                    return
            except Exception as e:
                if self.pairing and self.code:
                    self.notify("pair-failed", "Pairing interrupted. Compare a new code on both devices.")
                    return
                reason = "No response" if isinstance(e, asyncio.TimeoutError) else str(e)[:100]
                self.report((reason or type(e).__name__) + " • retrying")
            await asyncio.sleep(2)
