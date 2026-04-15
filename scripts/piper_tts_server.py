#!/usr/bin/env python3
"""
Offline TTS HTTP server for pokemon-access-bizhawk + Piper.

Contract (matches stubs/tolk.lua / BizHawk comm.httpPost):
  POST with Content-Type: application/x-www-form-urlencoded
  Body field: payload=<UTF-8 text>

Dependencies: Python 3.9+ standard library only.
External: Piper CLI + a .onnx voice model (+ matching .json next to the .onnx).

  Piper releases: https://github.com/rhasspy/piper/releases
  Voices (e.g. zh_CN): https://huggingface.co/rhasspy/piper-voices/tree/main/zh/zh_CN

Example (Windows, adjust paths):
  python piper_tts_server.py ^
    --piper D:\\Tools\\piper\\piper.exe ^
    --model D:\\Tools\\piper\\zh_CN-huayan-medium.onnx ^
    --host 127.0.0.1 --port 8787

Lua (before / beside loading pokemon.lua):
  POKEMON_ACCESS_TTS_URL = "http://127.0.0.1:8787/speak"
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import tempfile
import threading
import urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer

_lock = threading.Lock()


def _play_wav(path: str) -> None:
    if os.name == "nt":
        import winsound

        winsound.PlaySound(path, winsound.SND_FILENAME)
        return
    for cmd in (["paplay", path], ["aplay", "-q", path]):
        try:
            subprocess.run(cmd, check=True, capture_output=True)
            return
        except FileNotFoundError:
            continue
        except subprocess.CalledProcessError:
            continue
    try:
        subprocess.run(
            ["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", path],
            check=False,
            timeout=600,
        )
    except FileNotFoundError:
        print("No audio player found (install paplay, aplay, or ffplay). WAV saved at:", path, file=sys.stderr)


def speak(piper_exe: str, model: str, text: str) -> None:
    text = (text or "").strip()
    if not text:
        return
    fd, wav_path = tempfile.mkstemp(suffix=".wav")
    os.close(fd)
    try:
        subprocess.run(
            [piper_exe, "--model", model, "--output_file", wav_path],
            input=text.encode("utf-8"),
            check=True,
            capture_output=True,
        )
        _play_wav(wav_path)
    finally:
        try:
            os.unlink(wav_path)
        except OSError:
            pass


def make_handler(piper_exe: str, model: str):
    class H(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args) -> None:
            if os.environ.get("PIPER_TTS_DEBUG"):
                super().log_message(fmt, *args)

        def do_GET(self) -> None:
            path = (self.path or "/").split("?", 1)[0]
            if path in ("/", "/health"):
                body = b"piper-tts ok\n"
                self.send_response(200)
                self.send_header("Content-Type", "text/plain; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return
            self.send_error(404)

        def do_POST(self) -> None:
            path = (self.path or "/").split("?", 1)[0]
            if path not in ("/", "/speak"):
                self.send_error(404)
                return
            n = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(n) if n else b""
            try:
                qs = urllib.parse.parse_qs(raw.decode("utf-8", errors="replace"), keep_blank_values=True)
            except Exception:
                self.send_error(400, "bad body encoding")
                return
            parts = qs.get("payload")
            if not parts:
                self.send_error(400, "missing payload field")
                return
            text = parts[0]
            try:
                with _lock:
                    speak(piper_exe, model, text)
            except subprocess.CalledProcessError as e:
                err = (e.stderr or b"").decode("utf-8", errors="replace")[:2000]
                print("piper failed:", err, file=sys.stderr)
                self.send_error(500, "piper failed")
                return
            except OSError as e:
                print("piper/os error:", e, file=sys.stderr)
                self.send_error(500, "piper failed")
                return
            body = b"ok\n"
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    return H


def main() -> int:
    p = argparse.ArgumentParser(description="Piper offline TTS HTTP server for pokemon-access-bizhawk.")
    p.add_argument("--host", default=os.environ.get("PIPER_TTS_HOST", "127.0.0.1"))
    p.add_argument("--port", type=int, default=int(os.environ.get("PIPER_TTS_PORT", "8787")))
    p.add_argument(
        "--piper",
        default=os.environ.get("PIPER_EXE", "piper"),
        help="Path to piper executable (or on PATH).",
    )
    p.add_argument(
        "--model",
        default=os.environ.get("PIPER_MODEL", ""),
        help="Path to the .onnx model file.",
    )
    args = p.parse_args()
    if not args.model:
        print("Missing --model (or PIPER_MODEL).", file=sys.stderr)
        return 2
    if not os.path.isfile(args.model):
        print("Model file not found:", args.model, file=sys.stderr)
        return 2
    h = make_handler(args.piper, args.model)
    httpd = HTTPServer((args.host, args.port), h)
    print(
        f"Piper TTS listening on http://{args.host}:{args.port}/speak",
        "(POST payload=…); GET /health",
        file=sys.stderr,
    )
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down.", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
