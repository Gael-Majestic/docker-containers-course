"""A visit counter: each GET /count increments a Redis counter.

It talks to Redis over a plain TCP socket using RESP, Redis's wire protocol, so it needs no
third-party package: one command is an array of bulk strings, and the reply to INCR is an integer.
"""

import os
import socket
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

REDIS_HOST = os.environ.get("REDIS_HOST", "redis")
REDIS_PORT = int(os.environ.get("REDIS_PORT", "6379"))


def redis_command(*parts: str) -> bytes:
    payload = f"*{len(parts)}\r\n".encode()
    for part in parts:
        data = part.encode()
        payload += b"$%d\r\n%s\r\n" % (len(data), data)
    with socket.create_connection((REDIS_HOST, REDIS_PORT), timeout=2) as conn:
        conn.sendall(payload)
        return conn.recv(1024)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        if self.path == "/healthz":
            ok = redis_command("PING").startswith(b"+PONG")
            self.reply(200 if ok else 503, "ok\n" if ok else "redis unavailable\n")
        elif self.path == "/count":
            reply = redis_command("INCR", "visits")  # b":42\r\n"
            self.reply(200, f"{int(reply[1:].strip())}\n")
        else:
            self.reply(404, "not found\n")

    def reply(self, status: int, text: str) -> None:
        body = text.encode()
        self.send_response(status)
        self.send_header("content-type", "text/plain")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args: object) -> None:  # keep the logs quiet
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
