#!/usr/bin/env python3
"""Local server for the 2D Muscle Mask Painter (saves directly to characterzone/muscle_mask_edited.png)."""

import base64
import json
import threading
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT_MASK = ROOT / "characterzone" / "muscle_mask_edited.png"
HOST = "127.0.0.1"
PORT = 8765


class PainterHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def do_POST(self):
        if self.path != "/save-mask":
            self.send_error(404)
            return
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        payload = json.loads(body.decode("utf-8"))
        data_url = payload["dataUrl"]
        _, b64 = data_url.split(",", 1)
        OUT_MASK.parent.mkdir(parents=True, exist_ok=True)
        OUT_MASK.write_bytes(base64.b64decode(b64))
        print(f"[painter] Saved {OUT_MASK} ({OUT_MASK.stat().st_size // 1024} KB)", flush=True)
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(b'{"ok":true}')


def main():
    server = ThreadingHTTPServer((HOST, PORT), PainterHandler)
    scheme = "http"
    target = f"{scheme}://{HOST}:{PORT}/muscle_painter.html"
    print(f"[painter] Serving 2D Muscle Painter at {target}", flush=True)
    print("[painter] Press Ctrl+C in this terminal when you are done.", flush=True)
    threading.Timer(0.4, lambda: webbrowser.open(target)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n[painter] Stopped.")


if __name__ == "__main__":
    main()
