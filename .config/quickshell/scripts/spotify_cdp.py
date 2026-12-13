"""Minimal DevTools client for the Spotify desktop app (standard library only).
Start Spotify with: spotify --remote-debugging-port=9222
"""
import base64
import json
import os
import socket
import struct
import urllib.request
from urllib.parse import urlparse

PORT = int(os.environ.get("SPOTIFY_CDP_PORT", "9222"))


class Page:
    def __init__(self):
        # ignore any system HTTP proxy for this local request
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open(f"http://127.0.0.1:{PORT}/json/list", timeout=3) as r:
            targets = json.load(r)
        target = next(t for t in targets
                      if t.get("type") == "page" and "xpui" in t.get("url", ""))
        url = urlparse(target["webSocketDebuggerUrl"])
        self.sock = socket.create_connection(("127.0.0.1", url.port), timeout=10)
        self.file = self.sock.makefile("rb")
        key = base64.b64encode(os.urandom(16)).decode()
        self.sock.sendall((f"GET {url.path} HTTP/1.1\r\nHost: {url.netloc}\r\n"
                           "Upgrade: websocket\r\nConnection: Upgrade\r\n"
                           f"Sec-WebSocket-Key: {key}\r\n"
                           "Sec-WebSocket-Version: 13\r\n\r\n").encode())
        if b" 101 " not in self.file.readline():
            raise RuntimeError("websocket handshake refused")
        while self.file.readline() not in (b"\r\n", b""):
            pass

    def _read(self, n):
        data = self.file.read(n)
        if len(data) != n:
            raise RuntimeError("connection closed")
        return data

    def _send(self, payload, opcode=1):
        n = len(payload)
        head = bytes([0x80 | opcode])
        if n < 126:
            head += bytes([0x80 | n])
        elif n < 65536:
            head += bytes([0x80 | 126]) + struct.pack(">H", n)
        else:
            head += bytes([0x80 | 127]) + struct.pack(">Q", n)
        mask = os.urandom(4)
        self.sock.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

    def _recv(self):
        message = b""
        while True:
            first, second = self._read(2)
            n = second & 0x7F
            if n == 126:
                n = struct.unpack(">H", self._read(2))[0]
            elif n == 127:
                n = struct.unpack(">Q", self._read(8))[0]
            data = self._read(n)
            opcode = first & 0x0F
            if opcode == 8:
                raise RuntimeError("connection closed")
            if opcode == 9:
                self._send(data, 10)
                continue
            if opcode == 10:
                continue
            message += data
            if first & 0x80:
                return json.loads(message)

    def eval(self, expression):
        self._send(json.dumps({"id": 1, "method": "Runtime.evaluate", "params": {
            "expression": expression, "awaitPromise": True, "returnByValue": True}}).encode())
        while True:
            reply = self._recv()
            if reply.get("id") != 1:
                continue
            result = reply.get("result", {})
            if "error" in reply or "exceptionDetails" in result:
                raise RuntimeError(str(reply.get("error") or result["exceptionDetails"]))
            return result.get("result", {}).get("value")
