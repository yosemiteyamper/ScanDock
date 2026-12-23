import asyncio
import json
from pathlib import Path
import tempfile
import unittest
import uuid
from receiver.protocol import Session, ProtocolError, sign, LIMIT
from receiver.store import Store
from receiver.keyboard import safe
from receiver.transports import Worker

KEY = b"0123456789abcdef" * 2
ID = b"a" * 32
NONCE = b"b" * 32


def hello(challenge):
    ctx = b"SD1 " + challenge + b" " + ID + b" " + NONCE
    return ctx, b"H " + ID + b" " + NONCE + b" " + sign(KEY, b"H " + ctx)


def frame(ctx, seq=1, value="0000123", uid=None):
    data = dict(id=uid or str(uuid.uuid4()), value=value, format="Code 128", suffix="tab")
    body = str(seq).encode() + b" " + json.dumps(data, ensure_ascii=False).encode()
    return sign(KEY, b"D " + ctx + b" " + body) + b" " + body


class Tests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.calls = []
        self.store = Store(Path(tmp.name), lambda *_: None, lambda *args: self.calls.append(args))
        self.addCleanup(self.store.db.close)
        self.store.save(key=KEY.decode(), prefix="INV")
        self.s = Session(KEY, self.store.accept)
        self.ctx, self.h = hello(self.s.challenge)

    def test_authentication(self):
        self.store.armed = True
        for line in (b"", frame(self.ctx), self.h[:-1]+b"!", b"x"*(LIMIT+1)):
            with self.assertRaises(ProtocolError):
                self.s.receive(line)
        self.assertEqual(self.s.receive(self.h), b"R " + sign(KEY,b"R " + self.ctx) + b"\n")
        msg = frame(self.ctx)
        for forged in (msg.replace(b"123",b"456"), frame(self.ctx,2), self.h):
            with self.assertRaises(ProtocolError):
                self.s.receive(forged)
        self.assertEqual(self.calls, [])
        self.s.receive(msg)
        with self.assertRaises(ProtocolError):
            self.s.receive(msg)
        self.assertEqual(self.calls, [("INV0000123","tab")])
        with self.assertRaises(ProtocolError):
            Session(KEY,self.store.accept).receive(self.h)

    def test_history_and_dedup(self):
        self.s.receive(self.h)
        uid = str(uuid.uuid4())
        self.assertIn(b"stored", self.s.receive(frame(self.ctx,uid=uid)))
        self.assertEqual(self.calls, [])
        self.store.save(suffix="none")
        self.store.armed = True
        self.assertIn(b"duplicate", self.s.receive(frame(self.ctx,2,uid=uid)))
        self.assertIn(b"blocked", self.s.receive(frame(self.ctx,3,"a\tb")))
        self.assertIn(b"typed", self.s.receive(frame(self.ctx,4,"000ü")))
        self.assertEqual(self.calls,[("INV000ü","none")])
        self.assertEqual(self.store.recent()[-1][3],"0000123")
        for text in ["\n", "á\r", "\x00", "=1+2", " @test", "x"*1025, "\u202e"]:
            self.assertFalse(safe(text))

    def test_failure_disarms(self):
        self.store.armed = True
        self.store.output = lambda *_: 1/0
        self.s.receive(self.h)
        self.assertIn(b"failed",self.s.receive(frame(self.ctx)))
        self.assertFalse(self.store.armed)

    def test_tcp(self):
        # Use the same stream handler with an ephemeral loopback listener.
        worker = Worker(self.store, lambda *_: None)
        worker.task.cancel()
        with self.assertRaises(asyncio.CancelledError):
            worker.loop.run_until_complete(worker.task)
        worker.loop.close()
        async def check():
            done = asyncio.Event()
            async def handle(reader, writer):
                try:
                    await worker.stream(reader, writer)
                except OSError:
                    pass
                finally:
                    done.set()
            async with await asyncio.start_server(handle, "127.0.0.1", 0) as listener:
                r,w = await asyncio.open_connection("127.0.0.1", listener.sockets[0].getsockname()[1])
                ctx,h = hello((await r.readline())[4:-1])
                w.write(h+b"\n")
                self.assertEqual(await r.readline(), b"R " + sign(KEY,b"R " + ctx) + b"\n")
                wire = frame(ctx)+b"\n"
                for i in range(0,len(wire),20):
                    w.write(wire[i:i+20])
                    await w.drain()
                self.assertIn(b"1 stored",await r.readline())
                w.close()
                await w.wait_closed()
                await asyncio.wait_for(done.wait(),2)
        asyncio.run(check())


class PairTests(unittest.IsolatedAsyncioTestCase):
    async def test_probe_requires_matching_mode(self):
        # Exercise only the framing function. No radio or driver is involved.
        class Endpoint:
            pairing = True
            def report(self, text):
                pass
        reader = asyncio.StreamReader()
        writes = []
        async def send(data):
            writes.append(data)
        reader.feed_data(b"READY\n")
        with self.assertRaises(ProtocolError):
            await Worker.probe(Endpoint(), reader, send)
        reader.feed_data(b"PAIR")
        reader.feed_data(b"ING\n")
        await Worker.probe(Endpoint(), reader, send)
        self.assertEqual(writes, [b"LINK?\n"]*2)

    async def test_pair_confirmation(self):
        from receiver.pairing import Pairing
        a, b = Pairing(), Pairing()
        opening, code = a.open(b"KEY " + b.public + b"\n")
        self.assertRegex(code, "^[0-9]{6}$")
        self.assertEqual(opening, b"OPEN " + a.public + b"\n")
        with self.assertRaises(ProtocolError):
            a.open(b"KEY " + b.public + b"\n")
        for line in (b"", b"YES " + sign(a.key, b"receiver confirmed") + b"\n",
                     b"SAVED " + sign(a.key, b"saved") + b"\n"):
            with self.assertRaises(ProtocolError):
                a.verify(line)
        a.verify(b"YES " + sign(a.key, b"phone confirmed") + b"\n")
        a.verify(b"SAVED " + sign(a.key, b"saved") + b"\n", saved=True)
