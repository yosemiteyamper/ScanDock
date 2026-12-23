"""Use the compiled phone protocol against Receiver over real loopback TCP."""
import asyncio
from pathlib import Path
import socket
import subprocess
import tempfile
import unittest
from receiver.store import Store
from receiver.transports import Worker


@unittest.skipUnless(Path(".build/native").is_file(), "Build native host tests first")
class Interop(unittest.TestCase):
    def test_native(self):
        with tempfile.TemporaryDirectory() as path:
            store = Store(Path(path), lambda *_: None)
            store.save(key="0123456789abcdef"*2)
            worker = Worker(store, lambda *_: None)
            worker.task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                worker.loop.run_until_complete(worker.task)
            worker.loop.close()

            async def check():
                done = asyncio.Event()
                async def connected(r,w):
                    try:
                        await worker.stream(r,w)
                    except OSError:
                        pass
                    finally:
                        done.set()
                async with await asyncio.start_server(connected,"127.0.0.1",0) as listener:
                    with socket.create_connection(listener.sockets[0].getsockname()) as sock:
                        with subprocess.Popen([".build/native","--exchange"],stdin=sock,stdout=sock) as proc:
                            self.assertEqual(await asyncio.to_thread(proc.wait,timeout=10),0)
                    await asyncio.wait_for(done.wait(),2)

            asyncio.run(check())
            self.assertEqual(store.recent()[0][3:4], ("00042 café 🚚",))
            store.db.close()

    def test_phone_sockets(self):
        from receiver.transports import PORT
        from receiver.protocol import sign
        key = b"0123456789abcdef"*2
        with tempfile.TemporaryDirectory() as path:
            store = Store(Path(path), lambda *_: None)
            store.save(key=key.decode())
            worker = Worker(store, lambda *_: None)
            worker.task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                worker.loop.run_until_complete(worker.task)
            worker.loop.close()

            async def check(mode, manual):
                args = [".build/native","--link","-transport",mode]
                if manual:
                    args.extend(["-host","127.0.0.1"])
                before = len(store.recent())
                proc = await asyncio.create_subprocess_exec(*args)
                async def connected(r,w):
                    task = asyncio.create_task(worker.stream(r,w))
                    try:
                        while len(store.recent()) == connected.receipts:
                            if task.done():
                                await task
                                raise AssertionError("Session ended early")
                            await asyncio.sleep(.03)
                        connected.receipts += 1
                        # Allow the phone's next tick to read its signed receipt.
                        await asyncio.sleep(.4)
                    finally:
                        task.cancel()
                        await asyncio.gather(task,return_exceptions=True)
                connected.receipts = before
                try:
                    if mode == "Wi-Fi":
                        with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as beacon:
                            async with await asyncio.start_server(connected,"127.0.0.1",PORT) as listener:
                                while proc.returncode is None:
                                    if not manual:
                                        beacon.sendto(b"SD1 "+sign(key,b"SD1 discover"),("127.0.0.1",PORT+1))
                                    await asyncio.sleep(.2)
                    else:
                        for _ in range(2):
                            while True:
                                try:
                                    pair = await asyncio.open_connection("127.0.0.1",PORT)
                                    break
                                except OSError:
                                    await asyncio.sleep(.1)
                            await connected(*pair)
                    self.assertEqual(await proc.wait(),0)
                    self.assertEqual(len(store.recent()),before+2)
                    self.assertEqual(store.recent()[0][3],"00042")
                finally:
                    if proc.returncode is None:
                        proc.kill()
                        await proc.wait()

            for mode, manual in (("Wi-Fi",False),("Wi-Fi",True),("USB",False)):
                with self.subTest(mode=mode, manual=manual):
                    asyncio.run(asyncio.wait_for(check(mode,manual),16))
            store.db.close()

    def test_six_digit_pairing(self):
        from receiver.transports import PORT
        with tempfile.TemporaryDirectory() as path:
            store = Store(Path(path), lambda *_: None)
            self.addCleanup(store.db.close)
            old = store.settings["key"]
            events = []
            store.save(mode="USB")
            worker = Worker(store, lambda *args: events.append(args), pairing=True)
            worker.task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                worker.loop.run_until_complete(worker.task)
            worker.loop.close()

            async def check():
                phone = await asyncio.create_subprocess_exec(
                    ".build/native", "--pair", "-transport", "USB", stdout=asyncio.subprocess.PIPE)
                try:
                    while True:
                        try:
                            streams = await asyncio.open_connection("127.0.0.1", PORT)
                            break
                        except OSError:
                            await asyncio.sleep(.05)
                    session = asyncio.create_task(worker.stream(*streams))
                    try:
                        digits = (await phone.stdout.readline()).decode().strip()
                        self.assertRegex(digits, r"^[0-9]{6}$")
                        self.assertIn(("pair-code", digits), events)
                        worker.approve("different")
                        await asyncio.sleep(.25)
                        self.assertEqual(store.settings["key"], old)
                        self.assertFalse(worker.approved.is_set())
                        worker.approve(digits)
                        self.assertEqual(await phone.wait(), 0)
                    finally:
                        session.cancel()
                        await asyncio.gather(session, return_exceptions=True)
                finally:
                    if phone.returncode is None:
                        phone.kill()
                        await phone.wait()

            asyncio.run(asyncio.wait_for(check(), 12))
            self.assertNotEqual(store.settings["key"], old)
            self.assertFalse(store.armed)
            self.assertEqual(store.recent()[0][3:], ("00042", "stored"))
