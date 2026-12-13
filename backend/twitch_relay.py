"""One private, short-lived loopback endpoint for a single Qt video sink."""
from contextlib import closing
from http.server import BaseHTTPRequestHandler, HTTPServer
import secrets
import time


class _VideoHandler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass  # The local URL is a capability, never log it.

    def setup(self):
        self.request.settimeout(3)
        super().setup()

    def do_GET(self):
        server = self.server
        if self.path != server.path or self.headers.get("Host") != server.authority:
            self.send_error(404)
            return
        server.claimed = True
        self.request.settimeout(12)
        with closing(server.stream.open()) as reader:
            self.send_response(200)
            self.send_header("Content-Type", "video/mp2t")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "close")
            self.end_headers()
            start = time.monotonic()
            count = 0
            while True:
                chunk = reader.read(16384)
                if not chunk:
                    break
                self.wfile.write(chunk)
                count += len(chunk)
                now = time.monotonic()
                if now - start >= 2:
                    server.emit({"event": "rate", "bps": round(count * 8 / (now - start))})
                    start, count = now, 0
        server.complete = True


class _VideoServer(HTTPServer):
    def handle_error(self, *_):
        # Don't expose exception text, playlist URLs or request paths.
        pass


def serve(stream, quality, emit):
    with _VideoServer(("127.0.0.1", 0), _VideoHandler) as server:
        server.stream, server.emit = stream, emit
        server.authority = "127.0.0.1:" + str(server.server_port)
        server.path = "/" + secrets.token_hex(24) + ".ts"
        server.claimed = server.complete = False
        server.timeout = 1
        emit({"ok": True, "quality": quality, "relay": True,
              "url": "http://" + server.authority + server.path})
        deadline = time.monotonic() + 15
        while not server.claimed and time.monotonic() < deadline:
            server.handle_request()
        return server.complete
