#!/usr/bin/env python3
"""Section-aware forced alignment of synced lyrics JSON using stable-ts.

Preserves Gemini Hydrogen's exact phrases, repeats, BSB spelling, line breaks,
and instrumental interludes while snapping vocal onsets to audio timing via
per-section `stable-ts` alignment (so long instrumental/wordless bridges never
cause alignment collapse).

Usage:
    uv run --with stable-ts python3 tools/lyrics_sync/align_timestamps.py --all
    uv run --with stable-ts python3 tools/lyrics_sync/align_timestamps.py --dry-run phil_1_grace_peace_v1
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LYRICS_DIR = ROOT / "assets" / "lyrics"
CACHE_DIR = ROOT / "tools" / ".audio_cache"


def get_duration_ms(audio_path: Path) -> int:
    r = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(audio_path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    return int(round(float(r.stdout.strip()) * 1000))


def split_into_sections(lines: list[dict]) -> list[list[dict]]:
    """Group contiguous non-instrumental lines into vocal sections."""
    sections: list[list[dict]] = []
    current: list[dict] = []
    for line in lines:
        if line.get("isInstrumental", False) or not line.get("text", "").strip():
            if current:
                sections.append(current)
                current = []
        else:
            current.append(line)
    if current:
        sections.append(current)
    return sections


def extract_wav_slice(audio_path: Path, start_s: float, end_s: float, out_path: Path) -> None:
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-ss",
            f"{start_s:.3f}",
            "-to",
            f"{end_s:.3f}",
            "-i",
            str(audio_path),
            "-ac",
            "1",
            "-ar",
            "16000",
            str(out_path),
        ],
        check=True,
    )


def align_one(
    model,
    version_id: str,
    dry_run: bool = False,
    max_drift_ms: int = 3500,
    pad_s: float = 2.0,
) -> dict:
    lyrics_path = LYRICS_DIR / f"{version_id}.json"
    audio_path = CACHE_DIR / f"{version_id}.mp3"

    if not lyrics_path.exists():
        raise FileNotFoundError(f"Missing lyrics JSON: {lyrics_path}")
    if not audio_path.exists():
        raise FileNotFoundError(f"Missing audio file: {audio_path}")

    data = json.loads(lyrics_path.read_text(encoding="utf-8"))
    orig_lines = data.get("lines", [])
    duration_ms = get_duration_ms(audio_path)
    sections = split_into_sections(orig_lines)

    snapped = 0
    kept = 0
    deltas: list[int] = []

    new_lines: list[dict] = []
    with tempfile.TemporaryDirectory(prefix="lyrics_align_") as tmpdir:
        tmp_wav = Path(tmpdir) / "slice.wav"

        for entry in orig_lines:
            if entry.get("isInstrumental", False) or not entry.get("text", "").strip():
                new_lines.append({
                    "startMs": int(entry["startMs"]),
                    **({"endMs": int(entry["endMs"])} if entry.get("endMs") is not None else {}),
                    "text": "",
                    "isInstrumental": True,
                })
            else:
                new_lines.append({
                    "startMs": int(entry["startMs"]),
                    **({"endMs": int(entry["endMs"])} if entry.get("endMs") is not None else {}),
                    "text": entry["text"].strip(),
                })

        # Map each vocal section back to indices in new_lines
        section_indices: list[list[int]] = []
        cur: list[int] = []
        for idx, entry in enumerate(new_lines):
            if entry.get("isInstrumental", False):
                if cur:
                    section_indices.append(cur)
                    cur = []
            else:
                cur.append(idx)
        if cur:
            section_indices.append(cur)

        for s_idx, idxs in enumerate(section_indices):
            if not idxs:
                continue
            first_orig_s = new_lines[idxs[0]]["startMs"] / 1000.0
            last_entry = new_lines[idxs[-1]]
            last_orig_e = (last_entry.get("endMs") or (last_entry["startMs"] + 4000)) / 1000.0

            # Bound slice strictly so we don't bleed into adjacent sections across gaps
            prev_end_s = 0.0
            if s_idx > 0:
                prev_last = new_lines[section_indices[s_idx - 1][-1]]
                prev_end_s = (prev_last.get("endMs") or prev_last["startMs"]) / 1000.0
            next_start_s = duration_ms / 1000.0
            if s_idx + 1 < len(section_indices):
                next_start_s = new_lines[section_indices[s_idx + 1][0]]["startMs"] / 1000.0

            slice_start = max(prev_end_s, max(0.0, first_orig_s - pad_s))
            slice_end = min(next_start_s, min(duration_ms / 1000.0, last_orig_e + pad_s))
            if slice_end - slice_start < 1.0:
                kept += len(idxs)
                continue

            extract_wav_slice(audio_path, slice_start, slice_end, tmp_wav)
            text = "\n".join(new_lines[i]["text"] for i in idxs)
            res = model.align(str(tmp_wav), text, language="en", verbose=False, original_split=True)

            if len(res.segments) != len(idxs):
                kept += len(idxs)
                continue

            for local_i, line_idx in enumerate(idxs):
                seg = res.segments[local_i]
                orig_s = new_lines[line_idx]["startMs"]
                orig_e = new_lines[line_idx].get("endMs")
                cand_s = int(round((slice_start + seg.start) * 1000))
                cand_e = int(round((slice_start + seg.end) * 1000))

                # Guard against collapsed segments or wild outliers
                seg_dur = cand_e - cand_s
                drift = abs(cand_s - orig_s)
                if seg_dur >= 250 and drift <= max_drift_ms and 0 <= cand_s <= duration_ms:
                    new_lines[line_idx]["startMs"] = cand_s
                    new_lines[line_idx]["endMs"] = max(cand_s + 250, min(duration_ms, cand_e))
                    snapped += 1
                    deltas.append(drift)
                else:
                    if orig_e is not None:
                        new_lines[line_idx]["endMs"] = min(duration_ms, orig_e)
                    kept += 1

    # Enforce strict monotonic order and update instrumental boundaries to touch neighbors cleanly
    prev_start = 0
    for i, entry in enumerate(new_lines):
        if entry["startMs"] < prev_start:
            entry["startMs"] = prev_start
        if "endMs" in entry and entry["endMs"] < entry["startMs"]:
            entry["endMs"] = entry["startMs"]
        entry["startMs"] = min(entry["startMs"], duration_ms)
        if "endMs" in entry:
            entry["endMs"] = min(entry["endMs"], duration_ms)
        prev_start = entry["startMs"]

    for i, entry in enumerate(new_lines):
        if entry.get("isInstrumental", False):
            if i == 0 and len(new_lines) > 1:
                entry["startMs"] = 0
                entry["endMs"] = new_lines[1]["startMs"]
            elif i == len(new_lines) - 1 and i > 0:
                prev_end = new_lines[i - 1].get("endMs", new_lines[i - 1]["startMs"])
                entry["startMs"] = prev_end
                entry["endMs"] = duration_ms
            elif 0 < i < len(new_lines) - 1:
                prev_end = new_lines[i - 1].get("endMs", new_lines[i - 1]["startMs"])
                next_start = new_lines[i + 1]["startMs"]
                if prev_end <= next_start:
                    entry["startMs"] = prev_end
                    entry["endMs"] = next_start

    mean_delta = sum(deltas) / len(deltas) if deltas else 0.0
    max_delta = max(deltas) if deltas else 0
    print(
        f"[{version_id:30s}] sections={len(sections)} snapped={snapped:3d} kept={kept:2d} "
        f"| mean_shift={mean_delta:4.0f}ms max_shift={max_delta:4d}ms"
    )

    out = {
        "versionId": version_id,
        "trackId": data.get("trackId", ""),
        "reference": data.get("reference", ""),
        "lines": new_lines,
    }

    if not dry_run:
        tmp = lyrics_path.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        os.replace(tmp, lyrics_path)

    return {
        "versionId": version_id,
        "snapped": snapped,
        "kept": kept,
        "meanShiftMs": mean_delta,
        "maxShiftMs": max_delta,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("versions", nargs="*", help="Version IDs to align")
    parser.add_argument("--all", action="store_true", help="Align all JSON files in assets/lyrics/")
    parser.add_argument("--model", default="base", help="Whisper model size")
    parser.add_argument("--dry-run", action="store_true", help="Do not overwrite JSON files")
    parser.add_argument("--max-drift-ms", type=int, default=3500, help="Reject shifts larger than this")
    args = parser.parse_args()

    versions = sorted(p.stem for p in LYRICS_DIR.glob("*.json")) if args.all else args.versions
    if not versions:
        print("Specify version IDs or --all", file=sys.stderr)
        return 1

    import stable_whisper

    print(f"Loading stable_whisper model '{args.model}'...")
    model = stable_whisper.load_model(args.model)

    stats = []
    for vid in versions:
        try:
            stats.append(align_one(model, vid, dry_run=args.dry_run, max_drift_ms=args.max_drift_ms))
        except Exception as exc:
            print(f"  [ERROR] {vid}: {exc}", file=sys.stderr)

    if stats:
        total_snapped = sum(s["snapped"] for s in stats)
        total_kept = sum(s["kept"] for s in stats)
        avg = sum(s["meanShiftMs"] for s in stats) / len(stats)
        print(f"\nDone: {len(stats)} tracks | snapped={total_snapped} kept={total_kept} | avg mean_shift={avg:.0f}ms")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
