#!/usr/bin/env python3
"""Download all catalog MP3s into tools/.audio_cache/<version_id>.mp3."""

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG_PATH = ROOT / "assets" / "catalog.json"
CACHE_DIR = ROOT / "tools" / ".audio_cache"


def main() -> int:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    with open(CATALOG_PATH, "r", encoding="utf-8") as f:
        catalog = json.load(f)

    total = 0
    downloaded = 0
    skipped = 0
    failed = []

    for collection in catalog.get("collections", []):
        for track in collection.get("tracks", []):
            for version in track.get("versions", []):
                total += 1
                version_id = version["id"]
                url = version["url"]
                dest = CACHE_DIR / f"{version_id}.mp3"

                if dest.exists() and dest.stat().st_size > 1000:
                    skipped += 1
                    print(f"[skip] {version_id}.mp3 ({dest.stat().st_size} bytes)")
                    continue

                print(f"[fetch] {version_id} <- {url}")
                tmp = dest.with_suffix(".mp3.part")
                try:
                    req = urllib.request.Request(
                        url, headers={"User-Agent": "ScriptureSongs-LyricsSync/1.0"}
                    )
                    with urllib.request.urlopen(req, timeout=60) as resp:
                        with open(tmp, "wb") as out:
                            while True:
                                chunk = resp.read(65536)
                                if not chunk:
                                    break
                                out.write(chunk)
                    os.replace(tmp, dest)
                    downloaded += 1
                    print(f"[ok]   {version_id}.mp3 ({dest.stat().st_size} bytes)")
                except (urllib.error.URLError, OSError) as exc:
                    if tmp.exists():
                        tmp.unlink()
                    failed.append((version_id, str(exc)))
                    print(f"[fail] {version_id}: {exc}", file=sys.stderr)

    print(f"\nDone: {downloaded} downloaded, {skipped} skipped, {len(failed)} failed (of {total}).")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
