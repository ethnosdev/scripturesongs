# Store Screenshot Generator

Reproducible pipeline that renders the real Scripture Songs Flutter UI headlessly (with bundled fonts, `assets/catalog.json`, and `assets/lyrics/*.json`) and composites upload-ready marketing screenshots for the Apple App Store and Google Play Store.

## Quick Run

```bash
chmod +x tools/screenshots/generate.sh
./tools/screenshots/generate.sh
```

Or run the two stages separately:

```bash
flutter test tools/screenshots/capture_test.dart
python3 tools/screenshots/compose.py
```

## Requirements

- Flutter SDK (in `PATH`)
- Python 3 with Pillow (`PIL`)

## Customizing Copy or Order

Edit `tools/screenshots/config.json` to change headlines, subtitles, themes (`parchment`, `burgundy`, `indigo`, `olive`), or motifs (`arch`, `compass`, `botanical`, `horizon`), then re-run `python3 tools/screenshots/compose.py` (no Flutter re-render required!).

## Outputs (`supplemental/screenshots/`)

All PNGs are validated as opaque 24-bit RGB (no alpha channel) and under 8 MB.

### Apple App Store Connect
- `apple/iphone_6.3/` — **1206 × 2622** (portrait, iPhone with Dynamic Island medium display)
- `apple/iphone_duo_outer/` — **1398 × 2034** (portrait, iPhone Duo outer cover display)
- `apple/iphone_duo_inner/` — **2853 × 2007** (landscape, iPhone Duo inner unfolded display)
- `apple/ipad_13/` — **2752 × 2064** (landscape, required 13" iPad tier)
- `apple/header_3840x1646.png` — **3840 × 1646** (21:9 Product Page Header creative asset)
- `apple/search_results_3840x2560.png` — **3840 × 2560** (3:2 Search Results creative asset)

### Google Play Console
- `google_play/phone/` — **1080 × 1920** (portrait, 9:16)
- `google_play/tablet_7in/` — **1920 × 1080** (landscape, 16:9)
- `google_play/tablet_10in/` — **2560 × 1440** (landscape, 16:9)
- `google_play/feature_graphic_editorial.png` — **1024 × 500** matching warm-editorial candidate (`supplemental/feature_graphic.png` is left untouched)

## Slide Lineup
1. **Library Home** (`01_library`) — 3-zone Library + Live Lyrics on tablets
2. **Synced Lyrics** (`02_lyrics` / `02_theater`) — *Think on These Things* (Philippians 4:8–9)
3. **Album Detail** (`03_album`) — *1 John* tracklist (+ live lyrics on tablets)
4. **Book-Cover View** (`04_cover`) — *Jude* (*Now to Him Who Is Able*, Jude 24–25)
5. **Offline Downloads** (`05_downloads`) — all 3 books offline-ready
