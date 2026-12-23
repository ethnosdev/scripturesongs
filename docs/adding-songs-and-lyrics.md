# Adding Songs & Syncing Lyrics

This guide documents the workflow for adding new songs (or entire Bible books) to Scripture Songs, generating initial synced lyrics with an AI agent + `stable-ts`, and fine-tuning them in the local Lyrics Sync Studio.

---

## 1. Add the Track(s) to `assets/catalog.json`

Add the new collection or track entry in [catalog.json](../assets/catalog.json):

- Use **English Title Case** for track `title` values (e.g. `"Grace and Peace to You"`, `"For to Me to Live Is Christ"`).
- Give each version a unique `id` (e.g. `rom_1_power_v1`). Synced lyrics files are keyed by `version.id`, not `track.id`.
- For new Bible books, `subtitle` and `style` (`accent` hex + `motif`) are optional. If omitted, [book_cover_theme.dart](../lib/ui/theme/book_cover_theme.dart) assigns a deterministic warm palette and geometric motif automatically from the collection `id`:
  - Available motifs: `arch`, `botanical`, `compass`, `columns`, `horizon`, `seal`.

Example:
```json
{
  "id": "romans",
  "title": "Romans",
  "subtitle": "The Gospel of God",
  "style": {
    "accent": "#6B4423",
    "motif": "columns"
  },
  "tracks": [
    {
      "id": "rom_1_gospel",
      "title": "Not Ashamed of the Gospel",
      "reference": "Romans 1:16-17",
      "versions": [
        {
          "id": "rom_1_gospel_v1",
          "url": "https://scripturesongs.ethnos.dev/audio/romans/01-not-ashamed.mp3"
        }
      ]
    }
  ]
}
```

---

## 2. Cache the MP3 Audio Locally

Run from the repository root:

```bash
python3 tools/lyrics_sync/fetch_audio.py
```

This downloads any uncached MP3s from `assets/catalog.json` into `tools/.audio_cache/<version_id>.mp3` (already gitignored) and skips files that are already cached.

Optionally record exact durations with `ffprobe` (especially helpful before passing tracks longer than 5 minutes to an agent):

```bash
ffprobe -v error -show_entries format=duration \
  -of default=noprint_wrappers=1:nokey=1 \
  tools/.audio_cache/<version_id>.mp3
```

Multiply the printed seconds by `1000` to get `durationMs`.

---

## 3. Generate Initial Lyrics & Rough Timings with the Agent

Why use an agent first instead of pure forced alignment? Because AI-generated Scripture songs frequently repeat choruses/refrains, add instrumental intros/bridges, or slightly vary phrasing from raw Berean Standard Bible (BSB) text.

Ask an audio-capable agent (e.g., Gemini Hydrogen) to transcribe each cached MP3 into `assets/lyrics/<version_id>.json` using this prompt contract:

```text
Transcribe and timestamp this track:
- versionId: <version_id>
- trackId: <track_id>
- reference: <BSB reference>
- audioPath: /absolute/path/to/tools/.audio_cache/<version_id>.mp3
- durationMs: <exact duration in ms>
- outputPath: /absolute/path/to/assets/lyrics/<version_id>.json

Rules:
1. Read the FULL audio using read_file with AudioOptions {"StartTime": 0, "EndTime": durationMs}
   (important for songs longer than 5 minutes so nothing is truncated).
2. Transcribe every phrase actually sung, including all repeated choruses, refrains, and tags.
   Do not omit repeats or invent unsung verses. If the singer varies a word from BSB text,
   transcribe what is actually sung.
3. Break lyrics at natural vocal pauses into short phrases (~3–8 words, <= 40 characters)
   so lines sit cleanly centered without wrapping.
4. Use exact BSB spelling, capitalization (Christ Jesus, Lord, Spirit, God, Word, etc.),
   and natural punctuation.
5. Mark instrumental sections (including wordless "ooh"/"oh" bridges/outros) with:
   {"startMs": ..., "endMs": ..., "text": "", "isInstrumental": true}
   - Intro if first vocal starts after ~2500ms
   - Mid-song bridges/pauses longer than ~4000ms
   - Outro if >= 4000ms remains after the last sung word
6. Time every section independently (do not copy-paste offset timings from earlier verses).
   Keep lines sorted strictly ascending by startMs, integers within [0, durationMs].
7. Write valid pretty-printed JSON to outputPath.
```

Expected JSON schema (`assets/lyrics/<version_id>.json`):

```json
{
  "versionId": "rom_1_gospel_v1",
  "trackId": "rom_1_gospel",
  "reference": "Romans 1:16-17",
  "lines": [
    {
      "startMs": 0,
      "endMs": 6450,
      "text": "",
      "isInstrumental": true
    },
    {
      "startMs": 6450,
      "endMs": 9200,
      "text": "For I am not ashamed"
    }
  ]
}
```

---

## 4. Snap Timestamps with Section-Aware `stable-ts` Alignment

After the agent writes the initial JSON file(s), run the local forced-alignment pass to lock phrase onsets onto the actual vocals while preserving the agent's exact phrases, repeats, and interludes:

```bash
# Align one or more specific tracks:
uv run --with stable-ts python3 tools/lyrics_sync/align_timestamps.py <version_id> [<version_id_2> ...]

# Preview timing shifts without modifying files:
uv run --with stable-ts python3 tools/lyrics_sync/align_timestamps.py --dry-run <version_id>
```

> Avoid running `--all` once existing tracks have already been manually tuned, or it will re-align those already-perfected tracks.

Why section-aware? [align_timestamps.py](../tools/lyrics_sync/align_timestamps.py) slices each vocal section between `isInstrumental` markers before calling `stable-ts` (`base` model). That prevents alignment collapse across long instrumental or wordless bridges, and automatically falls back to the agent's original timestamp if an individual line collapses (`<250ms`) or drifts wildly (`>3500ms`).

*(Requires `uv` and `ffmpeg`, both already used on macOS in this project.)*

---

## 5. Fine-Tune Manually in Lyrics Sync Studio

Start the local web editor from the repo root:

```bash
python3 tools/lyrics_sync/server.py
```

Open **`http://127.0.0.1:8765`** in your browser. It reads `assets/catalog.json`, streams cached MP3s with HTTP `Range` seeking, shows a live gliding preview on the right, and saves directly to `assets/lyrics/<version_id>.json`.

### Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Space` | Play / Pause |
| `←` / `→` | Jump to previous / next phrase (seeks audio to that phrase's `startMs`) |
| `Cmd+←` / `Cmd+→` *(or `Ctrl`)* | Subtract / add `100ms` on the current phrase (**auto-replays from the new timing if playing**) |
| `Enter` | Stamp timestamp onto target line *(when Tap-to-Sync is ON)* |
| `Alt+←` / `Alt+→` | Seek ±2 seconds |
| `I` | Insert an instrumental interlude marker at current time |
| `Cmd+Z` / `Cmd+Shift+Z` *(or `Ctrl+Y`)* | Undo / Redo (up to 150 steps; also available via toolbar buttons) |
| `Cmd+S` / `Ctrl+S` | Save directly to `assets/lyrics/<version_id>.json` |

### Syncing Tips

- **Stamp the true vocal onset** in the studio. The Flutter app automatically applies a **global visual anticipation lead** (`anticipation = Duration(milliseconds: 350)` in [synced_lyrics_view.dart](../lib/ui/player/synced_lyrics_view.dart)) so phrases glide into focus slightly *before* they are sung, while tap-to-seek still jumps to the exact `startMs`.
- **Whole track feels shifted?** Use the **Shift ±ms** button in the top bar.
- **`endMs` stays in sync automatically:** Nudging `startMs` or running `Shift ±ms` shifts `endMs` along with it, and both the frontend and server clamp `endMs >= startMs`.
- **If you have unsaved edits** and need to adjust a line or recover from a mistake, use `Cmd+Z` before refreshing the tab.
- When saving changes to existing files, remember to **stop and re-run** the Flutter app (hot reload alone does not always re-bundle changed JSON assets).

---

## 6. Validate & Verify Before Committing

Quick schema check across all lyrics files in `assets/lyrics/`:

```bash
python3 -c "
import json, pathlib
cat = json.loads(pathlib.Path('assets/catalog.json').read_text())
errors = []
for col in cat['collections']:
    for track in col['tracks']:
        for ver in track['versions']:
            vid = ver['id']
            p = pathlib.Path('assets/lyrics') / f'{vid}.json'
            if not p.exists():
                errors.append(f'MISSING: {p}')
                continue
            data = json.loads(p.read_text(encoding='utf-8'))
            prev = -1
            for i, l in enumerate(data.get('lines', [])):
                s, e = l.get('startMs'), l.get('endMs')
                if not isinstance(s, int) or s < 0 or s < prev:
                    errors.append(f'{vid}[{i}]: bad startMs={s} (prev={prev})')
                if e is not None and (not isinstance(e, int) or e < s):
                    errors.append(f'{vid}[{i}]: bad endMs={e} (start={s})')
                if not l.get('isInstrumental') and not l.get('text', '').strip():
                    errors.append(f'{vid}[{i}]: empty non-instrumental text')
                prev = s
print('Errors:', len(errors))
for err in errors: print(' -', err)
raise SystemExit(1 if errors else 0)
"
```

Then run analyzer & tests:

```bash
flutter analyze --fatal-infos --fatal-warnings
flutter test
```

If you used **Shift ±ms** on a track and pushed the trailing instrumental outro's `endMs` past the MP3 length, clamp it back to the track's `ffprobe` duration before committing.
