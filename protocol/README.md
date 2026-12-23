# ScanDock wire protocol v1

The receiver challenges the scanner on every connection. Every line is UTF-8 followed by a single LF. Tokens are separated by one ASCII space. No CR. All hashes are lowercase hexadecimal. The scanner preserves the original Unicode text from the decoder. A scan is never parsed as a number.

## Transports

| Selected mode | Scanner | Receiver |
|---|---|---|
| Wi-Fi | Listen for a UDP broadcast on 48321, then dial the sender on TCP 48320. A manual IPv4 address skips discovery. | Listen on IPv4 TCP 48320 and broadcast the beacon about every two seconds while waiting. |
| USB | Listen on device loopback TCP 48320. | Ask the local usbmuxd service for ListDevices and Connect to a USB entry with PortNumber in network byte order. As a fallback choose iproxy and connect to computer loopback TCP 48320. |
| Bluetooth | Advertise a primary custom service, accept one subscribed central, send notifications and accept writes with response. | Scan by service UUID, subscribe before sending the challenge, write in 20-byte chunks. |

BLE service `638dd100-df36-4b6b-98bb-40f1975cc170` contains TX `638dd101-df36-4b6b-98bb-40f1975cc170` (phone to computer) and RX `638dd102-df36-4b6b-98bb-40f1975cc170` (computer to phone). Notifications target the selected central. Queue backpressure resumes on the Core Bluetooth readiness callback. Reassemble bytes before decoding UTF-8. A single LF may arrive in a separate fragment.

## Authentication and framing

The receiver generates 16 random bytes and displays the 32 hex characters in eight groups. Remove spaces and hyphens, then lowercase the text. The MAC key is these 32 ASCII bytes. MAC(x) is HMAC-SHA-256 of exactly x, rendered as 64 hex characters. The discovery datagram is `SD1 MAC(SD1 discover)` without LF. Its source is only a candidate address.

1. Receiver sends `SD1 challenge`. Challenge, scanner identifier and phone nonce are each 32 lowercase hex characters. Only the scanner identifier persists.
2. Both parties use the exact context `SD1 challenge identifier nonce`. The scanner sends `H identifier nonce MAC(H context)`.
3. Receiver checks the proof and replies `R MAC(R context)`. The phone verifies it before sending any scan.
4. Phone sends `MAC(D context body) body`. The body is a decimal sequence starting at 1, a space, then either the literal `ping` or the exact compact UTF-8 JSON bytes. Never reserialize before verification.
5. Receiver requires the next sequence. It sends `MAC(A context receipt) receipt`. A receipt is that sequence, a space and one of `pong`, `stored`, `typed`, `duplicate`, `blocked` or `failed`. The phone verifies the signature and sequence.

A scan has exactly four nonempty string fields.

```json
{"id":"40d343ce-aede-4c0a-b5ea-d7ab3340ab0a","format":"Code 128","value":"000042","suffix":"tab"}
```

The suffix is enter, tab or none. The local receiver override takes priority. Phone frames are limited to 16 KiB, values to 8192 UTF-8 bytes for transmission, keyboard text including prefix to 1024 characters. The scanner allows 16 outstanding messages. The receiver persists a scan UUID before attempting keyboard output. Signed receipts indicate the receiver's action. A typed receipt cannot prove acceptance by the focused program. Disconnects never cause automatic replay. Verify history before manually rescanning an unconfirmed item.

## Trust and failure model

- A paired peer knows the shared secret. Scanner IDs are for display and auditing. A peer with that secret can claim another ID. Use a separate receiver key per workstation and replace it if exposed. Replacing it disarms typing and disconnects the session.
- Authentication and integrity do not encrypt payloads. Treat barcode values and discovery activity as visible on the link. Prefer USB for confidential work. Use an isolated, trusted LAN. Do not expose port 48320 to the internet. This protocol has not had an independent security audit.
- There is one active transport at a time. Invalid proofs, oversized frames, out-of-order receipts and missing replies tear down the session. Pings start after six idle seconds. The phone times out at eight seconds for setup and eighteen seconds for a missing authenticated response. The receiver retries outbound connections after two seconds.
- History-only is the default at launch. Enabling typing gives the paired scanner access to the focused field until stopped or settings are changed. This persists through reconnection while the receiver stays open. Do not leave a shell, password field or destructive action focused. Control characters, invisible formatting, long text and potential formula prefixes are refused for keyboard output. Raw history and CSV preserve them. Import untrusted CSV as text.
