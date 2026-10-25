"""A server that shuts down gracefully on SIGTERM: it stops accepting work, finishes, and says so."""

import signal
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread


class Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        body = b"ok\n"
        self.send_response(200)
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args: object) -> None:
        pass


server = ThreadingHTTPServer(("0.0.0.0", 8000), Handler)


def on_sigterm(signum: int, frame: object) -> None:
    print("SIGTERM received: graceful shutdown", flush=True)
    # shutdown() waits for serve_forever() to return, so call it from another thread.
    Thread(target=server.shutdown).start()


signal.signal(signal.SIGTERM, on_sigterm)
print("server started", flush=True)
server.serve_forever()
time.sleep(0.2)  # stand-in for closing connections and flushing work
print("bye", flush=True)
sys.exit(0)
