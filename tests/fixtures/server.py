"""Tiny User API stand-in for the curl integration test (loopback only)."""

import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

STATE = {"hits": 0}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):  # keep test output clean
        pass

    def reply(self, status, body, headers=None):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.headers.get("Authorization") != "Bearer hbuat_integration":
            return self.reply(401, {"error": "unauthorized"})
        if self.path == "/flaky":
            STATE["hits"] += 1
            if STATE["hits"] == 1:
                return self.reply(429, {"error": "slow down"}, {"Retry-After": "0"})
        return self.reply(200, {"path": self.path, "ua": self.headers.get("User-Agent")})

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(length) or b"null")
        return self.reply(200, {"echo": body, "type": self.headers.get("Content-Type")})


server = HTTPServer(("127.0.0.1", 0), Handler)
print(server.server_address[1], flush=True)
sys.stdout.close()
server.serve_forever()
