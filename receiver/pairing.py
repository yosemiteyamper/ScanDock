"""One ephemeral comparison per explicit Pair action. No reusable PIN."""
import hmac
import re
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from .protocol import ProtocolError, sign

LABEL = b"ScanDock Pair v1"


class Pairing:
    def __init__(self):
        self.private = X25519PrivateKey.generate()
        self.public = self.private.public_key().public_bytes_raw().hex().encode()
        self.start = b"PAIR1 " + sign(LABEL, self.public) + b"\n"
        self.key = None

    def open(self, line):
        match = re.fullmatch(rb"KEY ([0-9a-f]{64})\n", line)
        if not match or self.key is not None:
            raise ProtocolError("Choose Pair receiver on the iPhone")
        peer = match[1]
        point = X25519PublicKey.from_public_bytes(bytes.fromhex(peer.decode()))
        shared = self.private.exchange(point)
        self.private = None
        material = HKDF(algorithm=hashes.SHA256(), length=32, salt=LABEL,
                        info=b"PAIR1 " + self.public + b" " + peer).derive(shared)
        self.key = material[:16].hex().encode()
        digits = int.from_bytes(material[16:20], "big") % 1000000
        return b"OPEN " + self.public + b"\n", f"{digits:06d}"

    def verify(self, line, saved=False):
        expected = (b"SAVED " + sign(self.key, b"saved") if saved else
                    b"YES " + sign(self.key, b"phone confirmed"))
        if not hmac.compare_digest(line, expected + b"\n"):
            raise ProtocolError("Pairing was not confirmed")
