"""Takes a simulator screenshot each time the screenshot tour asks for one.

Used by tool/take_screenshots.sh. The tour (integration_test/screenshots_test.dart)
calls http://127.0.0.1:8765/shot?name=<name> when a screen is ready, and this
saves docs/screenshots/<name>.png from the simulator given as the argument.
"""
import re
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

DEVICE = sys.argv[1]
OUT = "docs/screenshots"
WIDTH = "540"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        name = parse_qs(urlparse(self.path).query).get("name", [""])[0]
        if not re.fullmatch(r"[a-z0-9-]+", name):
            self.send_response(400)
            self.end_headers()
            return
        path = f"{OUT}/{name}.png"
        time.sleep(0.4)  # let the frame reach the screen
        subprocess.run(["xcrun", "simctl", "io", DEVICE, "screenshot", path], check=True, capture_output=True)
        subprocess.run(["sips", "--resampleWidth", WIDTH, path], check=True, capture_output=True)
        print("saved", path, flush=True)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
