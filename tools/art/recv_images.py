#!/usr/bin/env python3
"""브라우저에서 만든 그림을 로컬로 받는 작은 수신기 (127.0.0.1 전용).

  python tools/art/recv_images.py [저장폴더]      기본: assets/concept/hanbok_ref
브라우저 콘솔에서: fetch(src).then(r=>r.blob()).then(b=>fetch('http://127.0.0.1:8765/save?name=01_seonbi_1.png',{method:'POST',body:b}))
파일 이름은 영문·숫자·_-. 만 허용, 같은 이름이 있으면 덮어쓰지 않고 거부한다.
"""
import re
import secrets
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[2]
OUT = (Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets" / "concept" / "hanbok_ref").resolve()
if not OUT.is_relative_to(ROOT):
    sys.exit("저장 폴더는 저장소 내부여야 합니다.")
NAME = re.compile(r"^[A-Za-z0-9_\-]{1,80}\.(png|jpg|jpeg|webp)$")
TOKEN = secrets.token_urlsafe(24)
MAX_BYTES = 30_000_000


def _valid_image(data: bytes) -> bool:
    return (
        data.startswith(b"\x89PNG\r\n\x1a\n")
        or data.startswith(b"\xff\xd8\xff")
        or (len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP")
    )


class H(BaseHTTPRequestHandler):
    def _cors(self):
        origin = self.headers.get("Origin", "")
        if origin.startswith("http://127.0.0.1") or origin.startswith("http://localhost"):
            self.send_header("Access-Control-Allow-Origin", origin)
        self.send_header("Access-Control-Allow-Methods", "POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Token")

    def do_OPTIONS(self):
        self.send_response(204)
        self._cors()
        self.end_headers()

    def do_POST(self):
        if self.headers.get("X-Token", "") != TOKEN:
            self.send_response(403)
            self._cors()
            self.end_headers()
            self.wfile.write(b"forbidden")
            return
        q = parse_qs(urlparse(self.path).query)
        name = (q.get("name") or [""])[0]
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            n = -1
        dst = (OUT / name).resolve() if NAME.match(name) else None
        if dst is None or not dst.is_relative_to(OUT) or n <= 0 or n > MAX_BYTES:
            code, msg = 400, "bad name/size"
        elif dst.exists():
            code, msg = 409, "exists"
        else:
            data = self.rfile.read(n)
            if not _valid_image(data):
                code, msg = 415, "not an image"
            else:
                OUT.mkdir(parents=True, exist_ok=True)
                dst.write_bytes(data)
                code, msg = 200, f"ok {n}"
        print(code, name, msg, flush=True)
        self.send_response(code)
        self._cors()
        self.end_headers()
        self.wfile.write(msg.encode())


if __name__ == "__main__":
    print(f"받는 곳: {OUT}  (http://127.0.0.1:8765, X-Token: {TOKEN})", flush=True)
    ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
