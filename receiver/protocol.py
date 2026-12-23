"""One strict, ordered authenticated session per byte stream."""
import hashlib
import hmac
import json
import re
import secrets
import uuid

PORT = 48320
LIMIT = 16384
FORMATS = {"EAN-13", "EAN-8", "UPC-A", "UPC-E", "Code 128", "Code 39", "Code 93",
           "ITF", "QR Code", "Data Matrix"}
RESULTS = {"stored", "typed", "blocked", "failed", "duplicate"}


class ProtocolError(ValueError):
    pass


def sign(key, message):
    return hmac.new(key, message, hashlib.sha256).hexdigest().encode("ascii")


class Session:
    def __init__(self, key, handle):
        if not re.fullmatch(b"[0-9a-f]{32}", key):
            raise ValueError("Invalid pairing key")
        self.key = key
        self.handle = handle
        self.challenge = secrets.token_hex(16).encode()
        self.start = b"SD1 " + self.challenge + b"\n"
        self.device = None
        self.sequence = 0

    def receive(self, line):
        if len(line) > LIMIT or b"\n" in line or b"\r" in line:
            raise ProtocolError("Invalid frame")
        if not self.device:
            match = re.fullmatch(rb"H ([0-9a-f]{32}) ([0-9a-f]{32}) ([0-9a-f]{64})", line)
            if not match:
                raise ProtocolError("Invalid hello")
            device, nonce, proof = match.groups()
            self.context = b"SD1 " + self.challenge + b" " + device + b" " + nonce
            if not hmac.compare_digest(proof, sign(self.key, b"H " + self.context)):
                raise ProtocolError("Pairing key mismatch")
            self.device = device.decode()
            return b"R " + sign(self.key, b"R " + self.context) + b"\n"

        tag, _, body = line.partition(b" ")
        if not hmac.compare_digest(sign(self.key, b"D " + self.context + b" " + body), tag):
            raise ProtocolError("Invalid scan signature")
        seq, _, data = body.partition(b" ")
        if seq != str(self.sequence + 1).encode():
            raise ProtocolError("Unexpected sequence")
        self.sequence += 1
        if data == b"ping":
            result = "pong"
        else:
            try:
                scan = json.loads(data.decode("utf8"))
                if (type(scan) is not dict or set(scan) != {"value", "id", "format", "suffix"}
                        or not all(type(v) is str and v for v in scan.values())
                        or str(uuid.UUID(scan["id"])) != scan["id"].lower()
                        or scan["format"] not in FORMATS or scan["suffix"] not in ("enter", "tab", "none")
                        or len(scan["value"].encode("utf8")) > 8192):
                    raise ValueError
            except (ValueError, RecursionError, UnicodeError) as error:
                raise ProtocolError("Invalid scan") from error
            result = self.handle(self.device, scan)
            if result not in RESULTS:
                raise ProtocolError("Unexpected result")
        answer = seq + b" " + result.encode()
        return sign(self.key, b"A " + self.context + b" " + answer) + b" " + answer + b"\n"
