"""Lightweight HTTP server for Godot 4.8 single-threaded WebGL2/WASM build."""
import functools
import http.server
import mimetypes
import os
import socketserver
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "builds", "web"))
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8080

mimetypes.add_type("application/wasm", ".wasm")
mimetypes.add_type("application/octet-stream", ".pck")


class TFHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:
        sys.stdout.write(f"[WEB] {fmt % args}\n")
        sys.stdout.flush()


class ReusableTCPServer(socketserver.TCPServer):
    allow_reuse_address = True


def main() -> None:
    handler = functools.partial(TFHandler, directory=ROOT)
    with ReusableTCPServer(("127.0.0.1", PORT), handler) as httpd:
        print(f"Serving TinkerForge 3D Web build from {ROOT} at http://127.0.0.1:{PORT}/")
        sys.stdout.flush()
        httpd.serve_forever()


if __name__ == "__main__":
    main()
