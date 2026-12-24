# Scripture Songs

A Flutter app that puts the Berean Standard Bible (BSB) to music with offline playback and synced scrolling lyrics.

## Download

- [App Store (iOS)](https://apps.apple.com/app/scripture-songs/id6758008302)
- [Google Play (Android)](https://play.google.com/store/apps/details?id=dev.ethnos.scripturesongs)

## Documentation

- [Adding Songs & Syncing Lyrics](docs/adding-songs-and-lyrics.md) — Step-by-step guide for adding tracks to `assets/catalog.json`, generating initial timings with an AI agent + `stable-ts`, and fine-tuning them in the local Lyrics Sync Studio.
- [UI & Lyrics Plan](docs/ui-and-lyrics-plan.md) — Design and architecture specification for the editorial UI makeover and synced lyrics system.

## Lyrics Sync Studio

```bash
python3 tools/lyrics_sync/server.py
# Open http://127.0.0.1:8765
```

## Development

```bash
flutter pub get
flutter analyze --fatal-infos --fatal-warnings
flutter test
```
