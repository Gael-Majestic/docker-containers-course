"""A tiny web service used by the image-building lessons. It has one third-party dependency
(humanize) so that installing dependencies is a separate, cacheable step."""

import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import humanize

STARTED = time.time()


class Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        uptime = humanize.naturaldelta(time.time() - STARTED)
        body = f"hello from {os.uname().nodename}, up {uptime}\n".encode()
        self.send_response(200)
        self.send_header("content-type", "text/plain")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
