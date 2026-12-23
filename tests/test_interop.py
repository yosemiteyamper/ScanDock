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
