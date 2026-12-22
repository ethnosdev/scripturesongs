#!/usr/bin/env python3
"""Lightweight local web server for verifying and editing synced lyrics.

Usage:
    python3 tools/lyrics_sync/server.py
"""

from __future__ import annotations

import http.server
import json
import os
import re
import socketserver
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL_DIR = Path(__file__).resolve().parent
CATALOG_PATH = ROOT / "assets" / "catalog.json"
LYRICS_DIR = ROOT / "assets" / "lyrics"
CACHE_DIR = ROOT / "tools" / ".audio_cache"

HOST = "127.0.0.1"
PORT = int(os.environ.get("LYRICS_SYNC_PORT", "8765"))
SAFE_ID_RE = re.compile(r"^[a-zA-Z0-9_-]+$")


def load_catalog() -> dict:
    with open(CATALOG_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def find_version_info(version_id: str) -> dict | None:
    catalog = load_catalog()
    for col in catalog.get("collections", []):
        for track in col.get("tracks", []):
            for version in track.get("versions", []):
                if version.get("id") == version_id:
                    return {
                        "collectionId": col["id"],
                        "collectionTitle": col["title"],
                        "trackId": track["id"],
                        "title": track["title"],
                        "reference": track["reference"],
                        "versionId": version["id"],
                        "url": version["url"],
                    }
    return None


def validate_lyrics_payload(version_id: str, payload: object) -> tuple[bool, str, dict | None]:
    if not isinstance(payload, dict):
        return False, "Payload must be a JSON object.", None

    lines = payload.get("lines")
    if not isinstance(lines, list):
        return False, "'lines' must be a list.", None

    cleaned_lines = []
    prev_start = -1
    for i, item in enumerate(lines):
        if not isinstance(item, dict):
            return False, f"Line {i} must be an object.", None
        start_ms = item.get("startMs")
        if not isinstance(start_ms, (int, float)) or isinstance(start_ms, bool) or start_ms < 0:
            return False, f"Line {i} 'startMs' must be a non-negative integer.", None
        start_ms = int(round(start_ms))
        if start_ms < prev_start:
            return False, f"Line {i} 'startMs' ({start_ms}) is out of order (previous was {prev_start}).", None
        prev_start = start_ms

        is_inst = bool(item.get("isInstrumental", False))
        text = item.get("text", "")
        if not isinstance(text, str):
            return False, f"Line {i} 'text' must be a string.", None

        end_ms = item.get("endMs")
        if end_ms is not None:
            if not isinstance(end_ms, (int, float)) or isinstance(end_ms, bool) or end_ms < start_ms:
                return False, f"Line {i} 'endMs' must be >= startMs.", None
            end_ms = int(round(end_ms))

        entry: dict = {"startMs": start_ms}
        if end_ms is not None:
            entry["endMs"] = end_ms
        entry["text"] = "" if is_inst else text
        if is_inst:
            entry["isInstrumental"] = True
        cleaned_lines.append(entry)

    info = find_version_info(version_id) or {}
    out = {
        "versionId": version_id,
        "trackId": str(payload.get("trackId") or info.get("trackId") or ""),
        "reference": str(payload.get("reference") or info.get("reference") or ""),
        "lines": cleaned_lines,
    }
    return True, "", out


class LyricsSyncHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format: str, *args) -> None:
        print(f"[lyrics_sync] {self.address_string()} - {format % args}")

    def _send_json(self, status: int, data: object) -> None:
        body = json.dumps(data, indent=2, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_text(self, status: int, body_text: str, content_type: str = "text/plain; charset=utf-8") -> None:
        body = body_text.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path

        if path in ("/", "/index.html"):
            index_path = TOOL_DIR / "index.html"
            if not index_path.exists():
                self._send_text(404, "index.html not found")
                return
            self._send_text(200, index_path.read_text(encoding="utf-8"), "text/html; charset=utf-8")
            return

        if path == "/api/catalog":
            self._handle_get_catalog()
            return

        if path.startswith("/api/lyrics/"):
            version_id = path[len("/api/lyrics/"):]
            self._handle_get_lyrics(version_id)
            return

        if path.startswith("/api/audio/"):
            version_id = path[len("/api/audio/"):]
            self._handle_get_audio(version_id)
            return

        self._send_text(404, "Not found")

    def do_PUT(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path

        if path.startswith("/api/lyrics/"):
            version_id = path[len("/api/lyrics/"):]
            self._handle_put_lyrics(version_id)
            return

        self._send_text(404, "Not found")

    def _handle_get_catalog(self) -> None:
        catalog = load_catalog()
        collections_out = []
        for col in catalog.get("collections", []):
            tracks_out = []
            for track in col.get("tracks", []):
                versions_out = []
                for version in track.get("versions", []):
                    vid = version["id"]
                    lyrics_path = LYRICS_DIR / f"{vid}.json"
                    has_lyrics = False
                    line_count = 0
                    if lyrics_path.exists():
                        try:
                            data = json.loads(lyrics_path.read_text(encoding="utf-8"))
                            lines = data.get("lines", [])
                            if isinstance(lines, list) and len(lines) > 0:
                                has_lyrics = True
                                line_count = len(lines)
                        except (OSError, json.JSONDecodeError):
                            pass
                    audio_cached = (CACHE_DIR / f"{vid}.mp3").exists()
                    versions_out.append({
                        "id": vid,
                        "url": version["url"],
                        "hasLyrics": has_lyrics,
                        "lineCount": line_count,
                        "audioCached": audio_cached,
                    })
                tracks_out.append({
                    "id": track["id"],
                    "title": track["title"],
                    "reference": track["reference"],
                    "versions": versions_out,
                })
            collections_out.append({
                "id": col["id"],
                "title": col["title"],
                "subtitle": col.get("subtitle"),
                "style": col.get("style"),
                "tracks": tracks_out,
            })
        self._send_json(200, {"collections": collections_out})

    def _handle_get_lyrics(self, version_id: str) -> None:
        if not SAFE_ID_RE.match(version_id):
            self._send_json(400, {"error": "Invalid version id"})
            return
        info = find_version_info(version_id)
        if info is None:
            self._send_json(404, {"error": f"Unknown version id: {version_id}"})
            return

        lyrics_path = LYRICS_DIR / f"{version_id}.json"
        if lyrics_path.exists():
            try:
                data = json.loads(lyrics_path.read_text(encoding="utf-8"))
                self._send_json(200, data)
                return
            except (OSError, json.JSONDecodeError) as exc:
                self._send_json(500, {"error": f"Failed to read lyrics: {exc}"})
                return

        self._send_json(200, {
            "versionId": version_id,
            "trackId": info["trackId"],
            "reference": info["reference"],
            "lines": [],
        })

    def _handle_put_lyrics(self, version_id: str) -> None:
        if not SAFE_ID_RE.match(version_id):
            self._send_json(400, {"error": "Invalid version id"})
            return
        if find_version_info(version_id) is None:
            self._send_json(404, {"error": f"Unknown version id: {version_id}"})
            return

        try:
            content_length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self._send_json(400, {"error": "Invalid Content-Length"})
            return

        raw_body = self.rfile.read(content_length)
        try:
            payload = json.loads(raw_body.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            self._send_json(400, {"error": f"Invalid JSON: {exc}"})
            return

        ok, err, cleaned = validate_lyrics_payload(version_id, payload)
        if not ok or cleaned is None:
            self._send_json(400, {"error": err})
            return

        LYRICS_DIR.mkdir(parents=True, exist_ok=True)
        out_path = LYRICS_DIR / f"{version_id}.json"
        tmp_path = out_path.with_suffix(".json.tmp")
        tmp_path.write_text(json.dumps(cleaned, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        os.replace(tmp_path, out_path)

        self._send_json(200, {"ok": True, "path": str(out_path.relative_to(ROOT)), "lineCount": len(cleaned["lines"])})

    def _ensure_audio_cached(self, version_id: str) -> Path | None:
        info = find_version_info(version_id)
        if info is None:
            return None
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        dest = CACHE_DIR / f"{version_id}.mp3"
        if dest.exists() and dest.stat().st_size > 1000:
            return dest

        tmp = dest.with_suffix(".mp3.part")
        req = urllib.request.Request(
            info["url"], headers={"User-Agent": "ScriptureSongs-LyricsSync/1.0"}
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            with open(tmp, "wb") as out:
                while True:
                    chunk = resp.read(65536)
                    if not chunk:
                        break
                    out.write(chunk)
        os.replace(tmp, dest)
        return dest

    def _handle_get_audio(self, version_id: str) -> None:
        if not SAFE_ID_RE.match(version_id):
            self._send_text(400, "Invalid version id")
            return

        try:
            audio_path = self._ensure_audio_cached(version_id)
        except (urllib.error.URLError, OSError) as exc:
            self._send_text(502, f"Failed to fetch audio: {exc}")
            return

        if audio_path is None or not audio_path.exists():
            self._send_text(404, "Audio not found")
            return

        file_size = audio_path.stat().st_size
        range_header = self.headers.get("Range")

        start = 0
        end = file_size - 1
        status = 200

        if range_header and range_header.startswith("bytes="):
            spec = range_header[len("bytes="):].split(",")[0].strip()
            parts = spec.split("-")
            if len(parts) == 2:
                try:
                    if parts[0] == "":
                        suffix = int(parts[1])
                        start = max(0, file_size - suffix)
                    else:
                        start = int(parts[0])
                        if parts[1]:
                            end = min(file_size - 1, int(parts[1]))
                    if start > end or start >= file_size:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{file_size}")
                        self.send_header("Content-Length", "0")
                        self.end_headers()
                        return
                    status = 206
                except ValueError:
                    start = 0
                    end = file_size - 1
                    status = 200

        length = end - start + 1
        self.send_response(status)
        self.send_header("Content-Type", "audio/mpeg")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(length))
        if status == 206:
            self.send_header("Content-Range", f"bytes {start}-{end}/{file_size}")
        self.end_headers()

        with open(audio_path, "rb") as f:
            f.seek(start)
            remaining = length
            while remaining > 0:
                chunk = f.read(min(65536, remaining))
                if not chunk:
                    break
                try:
                    self.wfile.write(chunk)
                except BrokenPipeError:
                    break
                remaining -= len(chunk)


class ThreadedHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True


def main() -> None:
    LYRICS_DIR.mkdir(parents=True, exist_ok=True)
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    server = ThreadedHTTPServer((HOST, PORT), LyricsSyncHandler)
    print(f"Lyrics Sync Tool running at http://{HOST}:{PORT}")
    print(f"Lyrics dir: {LYRICS_DIR}")
    print(f"Audio cache: {CACHE_DIR}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down.")
        server.server_close()


if __name__ == "__main__":
    main()
