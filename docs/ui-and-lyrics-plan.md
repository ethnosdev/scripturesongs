# Scripture Songs — Full UI Makeover & Synced Lyrics Plan

> **Purpose**: This document is a complete, implementation-ready technical and design specification for a future coding agent. All product, aesthetic, UX, data, and tooling decisions have been finalized.

---

## 1. Executive Summary & Settled Decisions

| Area | Decision |
| --- | --- |
| **Visual Aesthetic** | Warm, reverent editorial — rich light (warm parchment) and dark (deep warm charcoal) themes with subtle album-tinted ambient gradients. |
| **Typography** | Bundled offline fonts in `assets/fonts/`: warm editorial serif (**Newsreader**) for book covers & headings; clean humanist sans-serif (**Plus Jakarta Sans**) for UI metadata and crisp scaled/blurred lyrics. |
| **Album Artwork** | **Typographic book-cover system only** — cohesive editorial book-jacket cards (curated color palette, subtle texture/geometric motif, serif book title) that scale automatically to all 66 Bible books with no custom illustrations required. |
| **Navigation (Mobile)** | Albums Home screen (pinned Favorites shortcut + album grid, subtle top-bar actions for Downloads & Settings with About inside Settings) → Album Detail tracklist → persistent bottom Mini-Player → expandable full-screen Now Playing sheet. |
| **Responsive Layout (iPad & macOS)** | Full multi-platform responsive design featuring a **persistent 3-zone desktop/tablet layout** (Left navigation/albums rail + Center browse/tracklist + Right live Now Playing/Lyrics pane) with a 1-click **Theater / Full-Window Lyrics** mode. |
| **Playback & Offline Model** | Keep the existing **download-first offline model** (tapping an un-downloaded track downloads it locally before playback), upgraded with a much cleaner Download Album banner/button in the Album Detail screen. |
| **Now Playing Default** | **Lyrics-first**: opens directly into the synced lyrics stage (compact header + playback controls below), with a 1-tap toggle to switch to the large editorial book-cover view (also the graceful fallback when a track has no lyrics yet). |
| **Lyrics Motion & Layout** | **Smooth 2D vertical glide** (Apple Music style — spring vertical scroll, scale up/down, opacity fade, subtle blur on distant lines; no 3D `rotateX` tilting). **Center-aligned short musical phrases** broken at natural song transition points so lines generally avoid wrapping. |
| **Lyrics Interactivity** | Tap any line to seek audio directly to it; manual scroll to peek ahead/behind with automatic snap-back after inactivity; subtle pulsing interlude dots during instrumental intros/bridges/pauses. |
| **Lyrics Storage** | Bundled offline JSON files in `assets/lyrics/<version_id>.json` alongside `assets/catalog.json` (~50 KB total for 34 tracks). |
| **Timing Pipeline** | **Gemini 4 Hydrogen first** (listening directly to MP3s via Antigravity's native audio `read_file` tool + BSB passage reference) with a **2-song calibration benchmark**. If timing is tight, fan out across all 34 tracks in parallel; if timestamps drift, add a local Python `stable-ts` (`uv` + `ffmpeg`) alignment snap pass. |
| **Manual Verification Tool** | Lightweight local web tool in `tools/lyrics_sync/` (single-command Python server + HTML/JS UI) with live gliding lyrics preview, Spacebar tap-to-sync, ±100ms nudge, inline phrase editing, and direct save to `assets/lyrics/<version_id>.json`. |
| **Secondary Screens** | Full cohesive warm editorial refresh across Onboarding, Downloads, Settings, and About. |

---

## 2. Current Codebase Audit & Required Architectural Changes

### Relevant Existing Files
- `pubspec.yaml` — Flutter SDK (`^3.10.7`), uses `material_ui: ^1.14.0` (keep `package:material_ui/material_ui.dart` import convention consistent), `just_audio`, `just_audio_background`, `audio_video_progress_bar`, `get_it`, `shared_preferences`, `path_provider`, `http`, `share_plus`.
- `assets/catalog.json` — 3 collections (`philippians`: 20 tracks, `1john`: 8 tracks, `jude`: 6 tracks — **34 tracks total**). Each track has `id`, `title`, `reference`, and `versions: [{id, url}]`.
- `lib/models/catalog_models.dart` — `Catalog`, `Collection`, `Track`, `Version`.
- `lib/services/api_service.dart` — loads and caches `assets/catalog.json`.
- `lib/services/audio_manager.dart` — wraps `just_audio` `AudioPlayer`, exposes `ValueNotifier`s for `currentSongNotifier`, `playButtonNotifier`, `loopModeNotifier`, `progressNotifier`.
- `lib/services/download_manager.dart` — manages per-track download state (`TrackStatus`), progress (`trackProgresses`), and `getActiveVersion(track)`.
- `lib/services/storage_service.dart` — stores MP3s as `${appDocsDir}/${versionId}.mp3`.
- `lib/services/user_settings.dart` — persists `themeMode`, `favoriteSongIds`, `hasSeenOnboarding`, `preferredVersion`, and playback restoration state (`lastCollection`, `lastTrack`, `lastPositionMs`).
- `lib/ui/home/home_manager.dart` — currently couples the *displayed* collection to the *playing* collection (`loadCollection` calls `_audioManager.stop()`).
- `lib/ui/home/home_screen.dart` — single screen with `Drawer`, fixed 200px top player/download box, and flat `ListView`.
- `lib/ui/onboarding/onboarding_screen.dart`, `lib/ui/downloads/downloads_screen.dart`, `lib/ui/settings/settings_screen.dart`, `lib/ui/about/about_screen.dart`.

### Critical Architectural Refactors
1. **Decouple Browsed Collection from Active Playing Queue** (`HomeManager`):
   - Today, `HomeManager.loadCollection(id)` calls `_audioManager.stop()`. In the new Albums Home / Album Detail / 3-Zone Desktop UI, browsing into a different album **must never interrupt currently playing audio**.
   - Split state cleanly into:
     - `playingCollectionId` & `playingTracks` (what is currently loaded in `AudioManager`'s playlist queue, persisted via `UserSettings.savePlaybackState`).
     - `playingTrackNotifier` / `playingCollectionNotifier` (so the Mini-Player, Now Playing sheet, and ambient gradient always know which album/palette owns the currently playing track — even when playing from `favorites`, resolve the track's parent `Collection` for its book-cover palette!).
     - Browsing an album simply reads from `ApiService` (or `favoritesNotifier`) without touching `AudioManager`. Only when the user taps a track (or "Play Album") in a different collection does `HomeManager` switch `playingCollectionId`, sync the downloaded playlist for that collection, and start playback.
2. **Sharper Position Updates for Lyrics Sync** (`AudioManager`):
   - Replace `_audioPlayer.positionStream` with `_audioPlayer.createPositionStream(minPeriod: const Duration(milliseconds: 100), maxPeriod: const Duration(milliseconds: 150))` so lyric phrase transitions fire promptly (~100ms precision) without excessive UI rebuilds.
   - Keep `progressNotifier` updates lightweight, and in the lyrics view only trigger scroll/visual animations when `activeLineIndex` actually changes (computed via binary search).
3. **Preserve All Existing User Data & Restoration**:
   - Keep all `SharedPreferences` keys in `UserSettings` untouched so existing users retain their theme, favorites, onboarding completion, downloaded files, and last playback position seamlessly.

---

## 3. Phase 1 — Data Models, Lyrics Schema, Book Metadata & Offline Fonts

### 3.1 Lyrics JSON Schema (`assets/lyrics/<version_id>.json`)
Key lyrics files by `version.id` (e.g., `assets/lyrics/phil_1_grace_peace_v1.json`) so future alternate song versions are supported automatically.

```json
{
  "versionId": "phil_1_grace_peace_v1",
  "trackId": "phil_1_grace_peace",
  "reference": "Philippians 1:1-2",
  "lines": [
    {
      "startMs": 0,
      "endMs": 8400,
      "text": "",
      "isInstrumental": true
    },
    {
      "startMs": 8400,
      "endMs": 11900,
      "text": "Paul and Timothy,"
    },
    {
      "startMs": 11900,
      "endMs": 15800,
      "text": "servants of Christ Jesus,"
    }
  ]
}
```

**Schema Rules**:
- `lines` MUST be sorted strictly ascending by `startMs`.
- `startMs` (int, required): exact onset time in milliseconds when the phrase begins (or when an instrumental section begins).
- `endMs` (int, optional): when the phrase ends; used to detect gaps if an explicit instrumental entry isn't present.
- `text` (String, required): short musical phrase (empty string `""` when `isInstrumental` is `true`).
- `isInstrumental` (bool, optional, default `false`): renders subtle pulsing interlude dots when active (used for intros, instrumental bridges, or >4s vocal pauses).

### 3.2 Dart Models & `LyricsService`
- Create `lib/models/lyrics_models.dart`:
  - `LyricLine({required int startMs, int? endMs, required String text, bool isInstrumental = false})`
  - `SyncedLyrics({required String versionId, required String trackId, required String reference, required List<LyricLine> lines})`
  - Method `int activeIndexAt(Duration position)` using binary search (`O(log n)`): returns the greatest index where `lines[i].startMs <= position.inMilliseconds`, or `-1` if before the first line.
- Create `lib/services/lyrics_service.dart` (register as lazy singleton in `lib/services/service_locator.dart`):
  - `Future<SyncedLyrics?> getLyricsForVersion(String versionId)` — checks in-memory cache first, then attempts `rootBundle.loadString('assets/lyrics/$versionId.json')`. Catches `FlutterError` / asset-not-found cleanly and caches `null` so missing lyrics never throw or re-fail.
  - `Future<bool> hasLyricsForVersion(String versionId)` convenience helper.

### 3.3 Typographic Book-Cover Metadata (`assets/catalog.json` + Deterministic Fallback)
Add optional `style` metadata to collections in `assets/catalog.json` while keeping parsing backward-compatible:
```json
{
  "id": "philippians",
  "title": "Philippians",
  "subtitle": "Epistle of Joy",
  "style": {
    "accent": "#8B3A3A",
    "motif": "arch"
  },
  "tracks": [...]
}
```
- Update `Collection` in `lib/models/catalog_models.dart` to accept optional `subtitle`, `accentHex`, and `motif`.
- Create `lib/ui/theme/book_cover_theme.dart` with:
  - Curated editorial palettes for existing collections:
    - **Philippians**: Warm Burgundy / Antique Gold (`#7D3238` / `#C9A461`)
    - **1 John**: Deep Midnight Indigo / Warm Amber (`#243B55` / `#D4A359`)
    - **Jude**: Forest Olive / Burnished Bronze (`#2F4A3C` / `#C49B66`)
    - **Favorites** (virtual collection): Warm Terracotta / Cream Gold (`#8C4A32` / `#E0B973`)
  - A curated ring of **12 warm editorial palettes** + **6 minimal geometric SVG/CustomPainter motifs** (`arch`, `botanical`, `compass`, `columns`, `horizon`, `seal`) deterministically assigned by hashing `collection.id` when `style` is omitted — ensuring all 66 Bible books automatically look cohesive and distinct without manual art.

### 3.4 Offline Fonts & Asset Registration (`pubspec.yaml`)
- Download SIL-OFL font files into `assets/fonts/`:
  - **Newsreader** (`Newsreader-Regular.ttf`, `Newsreader-Medium.ttf`, `Newsreader-SemiBold.ttf`, `Newsreader-Italic.ttf`)
  - **Plus Jakarta Sans** (`PlusJakartaSans-Regular.ttf`, `PlusJakartaSans-Medium.ttf`, `PlusJakartaSans-SemiBold.ttf`, `PlusJakartaSans-Bold.ttf`)
- Register fonts and `assets/lyrics/` in `pubspec.yaml`:
  ```yaml
  flutter:
    uses-material-design: true
    assets:
      - assets/logo.jpg
      - assets/catalog.json
      - assets/lyrics/
    fonts:
      - family: Newsreader
        fonts:
          - asset: assets/fonts/Newsreader-Regular.ttf
          - asset: assets/fonts/Newsreader-Medium.ttf
            weight: 500
          - asset: assets/fonts/Newsreader-SemiBold.ttf
            weight: 600
          - asset: assets/fonts/Newsreader-Italic.ttf
            style: italic
      - family: PlusJakartaSans
        fonts:
          - asset: assets/fonts/PlusJakartaSans-Regular.ttf
          - asset: assets/fonts/PlusJakartaSans-Medium.ttf
            weight: 500
          - asset: assets/fonts/PlusJakartaSans-SemiBold.ttf
            weight: 600
          - asset: assets/fonts/PlusJakartaSans-Bold.ttf
            weight: 700
  ```

---

## 4. Phase 2 — Local Lyrics Verification & Tap-to-Sync Web Tool (`tools/lyrics_sync/`)

Build this **before** generating all 34 timing files so the Phase 3 calibration benchmark can be immediately inspected and audited in the browser.

### 4.1 Architecture
- `tools/lyrics_sync/server.py` — lightweight stdlib Python 3 HTTP server (zero pip dependencies required) started via `python3 tools/lyrics_sync/server.py` (serves on `http://127.0.0.1:8765`).
  - Reads `assets/catalog.json` to list all collections & tracks.
  - Endpoints:
    - `GET /api/catalog` — returns collections, tracks, and whether `assets/lyrics/<version_id>.json` exists + line count.
    - `GET /api/audio/<version_id>` — serves the MP3 from `tools/.audio_cache/<version_id>.mp3` (downloading from the `catalog.json` URL on first access and supporting HTTP `Range` headers so browser seeking works smoothly!).
    - `GET /api/lyrics/<version_id>` — returns existing JSON or a blank template.
    - `PUT /api/lyrics/<version_id>` — validates schema (sorted `startMs`, valid fields) and writes pretty-printed JSON directly to `assets/lyrics/<version_id>.json`.
- Add `tools/.audio_cache/` to `.gitignore`.

### 4.2 Browser Editor UI (`tools/lyrics_sync/index.html`)
A clean, self-contained single-page HTML/CSS/JS app with 3 panels:
1. **Left Sidebar**: Tracks grouped by album (Philippians, 1 John, Jude) with green/gray synced badges and search filter.
2. **Center Editor & Transport**:
   - Audio controls: Play/Pause (`Shift+Space`), Skip ±2s (`Left`/`Right`), playback speed (`0.75x`, `1.0x`, `1.25x`), scrubber with millisecond readout.
   - **Tap-to-Sync Mode**: Highlight next un-timed (or selected) line; pressing `Space` stamps the current audio `startMs` onto that line and advances to the next line. Pressing `I` inserts an instrumental interlude marker at the current timestamp.
   - **Per-Line Table**: Each row displays timestamp (`MM:SS.mmm`), `−100ms` / `+100ms` quick nudge buttons, play-from-here button, editable phrase text, instrumental toggle, split-line / insert-below / delete buttons.
   - **Bulk Tools**: Global offset shift (`±ms` for every line in a track), "Paste raw phrases" modal (splits pasted text by newline into untimed lines ready for Spacebar tapping), and **Save to Repo** button (`Cmd+S`).
3. **Right Live Preview**:
   - Mirrors the Flutter app's exact **center-aligned 2D vertical gliding lyrics** in real time as the audio plays, including active highlight, fade/blur on surrounding lines, and pulsing interlude dots — so the author immediately feels whether a line cue is half a beat early or late.

---

## 5. Phase 3 — Automated Lyrics Extraction & Timing Pipeline (Gemini 4 Hydrogen + Calibration Gate)

Because the songs were generated with Suno and ElevenLabs from Berean Standard Bible (BSB) text, songs frequently repeat choruses/refrains, add instrumental intros/bridges, or vary phrasing slightly from raw verses. Pure text-only forced alignment against raw BSB text would break on repeated lines.

### 5.1 Step 1: Local Audio Cache Script
- Create `tools/lyrics_sync/fetch_audio.py` to download all 34 MP3s listed in `assets/catalog.json` into `tools/.audio_cache/<version_id>.mp3` (skipping already-cached files).

### 5.2 Step 2: 2-Song Calibration Benchmark (Gemini 4 Hydrogen)
Select 2 representative tracks:
1. A shorter track: `phil_1_grace_peace_v1` (Philippians 1:1–2)
2. A longer, multi-section track: `phil_2_let_this_mind_v1` (Philippians 2:5–11)

Run an Antigravity agent/subagent using **Gemini 4 Hydrogen** that reads each cached MP3 natively via `read_file` (with `AudioOptions`) alongside the BSB text for that track's `reference`, following this **strict extraction prompt contract**:
- **Listen to the full song** and transcribe *every phrase actually sung*, including all repeated choruses, refrains, or rearranged lines. Do NOT omit repeats or invent unsung verses.
- **Short, natural musical phrases**: Break lyrics at natural vocal pauses and musical transitions into short phrases (**target ~3–8 words, ideally ≤ 40 characters**) so phrases sit cleanly on a single centered line without wrapping. Never dump an entire Bible verse onto one line.
- **BSB Text Grounding**: Use exact Berean Standard Bible spelling, capitalization (e.g., *Christ Jesus*, *Lord*, *Spirit*, *God*), and natural punctuation.
- **Instrumental Sections**: Include `{"startMs": ..., "text": "", "isInstrumental": true}` for the opening intro (if vocals start after ~2.5s) and any mid-song instrumental bridge/pause longer than ~4 seconds.
- **Output**: Write valid JSON directly to `assets/lyrics/<version_id>.json`.

### 5.3 Step 3: Calibration Decision Gate
Launch `python3 tools/lyrics_sync/server.py` and review the 2 benchmark tracks in the live preview:
- **Path A — Timing is tight (consistent within ~≤300ms)**:
  - Fan out **Gemini 4 Hydrogen** in parallel across the remaining 32 tracks (using `run_workflow` or batched parallel subagents) to generate all `assets/lyrics/<version_id>.json` files.
  - Spot-check and nudge any imperfect cues in `tools/lyrics_sync/`.
- **Path B — Noticeable timestamp drift (>400ms) on longer songs**:
  - Still use **Gemini 4 Hydrogen** to produce the exact sung phrase list, natural short line breaks, BSB-corrected spelling, and interlude placement for all 34 tracks.
  - Add `tools/lyrics_sync/align_timestamps.py` powered by local `stable-ts` (invoked via `uv run --with stable-ts`, leveraging the already-installed `uv` and `ffmpeg` on macOS) to run forced alignment (`model.align(...)`) of Hydrogen's exact phrase list against each MP3 — locking every `startMs` / `endMs` to ~50–150ms vocal onset accuracy while preserving Hydrogen's exact phrases and line breaks.
  - Verify & tweak edge cases in `tools/lyrics_sync/`.

---

## 6. Phase 4 — Warm Editorial Design System & Typographic Book-Cover System

### 6.1 Theme Tokens (`lib/ui/theme/app_theme.dart`)
Create `AppTheme.light()` and `AppTheme.dark()` using `ThemeExtension<EditorialColors>` for semantic editorial tokens:

| Token | Light Mode (Warm Parchment) | Dark Mode (Warm Charcoal) |
| --- | --- | --- |
| `background` | `#FAF7F2` | `#12100E` |
| `surface` | `#F3EDE3` | `#1C1916` |
| `surfaceElevated` | `#FFFFFF` | `#26221E` |
| `borderSubtle` | `#E4DCCE` | `#322C26` |
| `inkPrimary` | `#1F1B17` | `#F4EFE6` |
| `inkSecondary` | `#665D53` | `#A99F94` |
| `inkTertiary` | `#998E82` | `#6E665D` |
| `brandAccent` | `#8B3A3A` (Warm Burgundy) | `#D4A359` (Warm Antique Gold) |

### 6.2 Typography Hierarchy
- **Display / Book Titles / Screen Titles**: `Newsreader`, medium/semibold, subtle negative letter spacing (`-0.3` to `-0.5`).
- **UI Labels / Track Titles / Metadata**: `PlusJakartaSans`, crisp weight hierarchy (semibold track titles, regular references in `inkSecondary`).
- **Synced Lyrics**: `PlusJakartaSans`, semibold/bold, centered, generous line height (`1.28`), tabular/clean spacing so scaling and opacity transitions remain razor-sharp.

### 6.3 `BookCoverCard` Widget (`lib/ui/widgets/book_cover_card.dart`)
A reusable, scalable editorial book-jacket component supporting sizes (`micro` 44px for mini-player/list, `card` for album grid, `hero` 180–240px for album detail & Now Playing cover mode):
- Soft 4:5 (book-like) or 1:1 (compact badge) aspect ratio with subtle rounded corners (`12–16px`) and gentle elevation shadow.
- Rich dual-tone linear/radial gradient derived from the collection's curated palette.
- Subtle editorial details rendered with `CustomPainter` (no external image assets):
  - Delicate vertical book-spine crease line near the left edge.
  - Fine inset double-hairline frame (`opacity: 0.22`) at medium/hero sizes.
  - Tasteful translucent geometric motif watermark (`arch`, `columns`, `horizon`, etc., `opacity: 0.12`).
- Centered or lower-third `Newsreader` serif title (e.g., *Philippians*, *1 John*, *Jude*) + small uppercase tracked subtitle/label (e.g., `20 SONGS` or `EPISTLE OF JOY`) on `card` and `hero` sizes.

### 6.4 `AmbientBackdrop` Widget (`lib/ui/widgets/ambient_backdrop.dart`)
- Used behind the Now Playing view and Theater Mode.
- `AnimatedContainer` (`Duration(milliseconds: 650)`, `Curves.easeInOut`) smoothly cross-fading a deep, low-glare radial + vertical gradient derived from the active album's accent color blended into the warm dark/light base — ensuring high WCAG contrast for the active lyric text in both Light and Dark themes.

---

## 7. Phase 5 — Synced Lyrics Stage & Now Playing Experience

### 7.1 `SyncedLyricsView` (`lib/ui/player/synced_lyrics_view.dart`)
Implements the smooth 2D vertical gliding lyrics stage:

**Layout & Centering**:
- Uses a `ScrollController` (or custom `ListView` with generous top & bottom viewport padding equal to `viewportHeight * 0.45`) so the first and last phrases can both sit dead-center vertically.
- Measures/caches each item's `GlobalKey` / rendered `RenderBox` height (or uses `Scrollable.ensureVisible(..., alignment: 0.5)` / computed offset targeting `centerY`) so variable-height wrapped phrases still align cleanly to the vertical center.

**Smooth 2D Vertical Glide Animation**:
- Listens to `AudioManager.progressNotifier` and resolves `activeIndex = syncedLyrics.activeIndexAt(position)`.
- Only initiates a scroll animation when `activeIndex` changes (and user is not manually scrolling):
  - Smooth spring/deceleration scroll (`Duration(milliseconds: 480)`, `Curves.easeOutCubic`) gliding the previous active line upward and bringing the newly active line into vertical center.
- **Per-Line Visual Styling** (animated via `AnimatedScale`, `AnimatedOpacity`, and subtle `ImageFilter.blur` / `TweenAnimationBuilder`, `Duration(milliseconds: 380)`, `Curves.easeOutCubic`):
  - **Active (`index == activeIndex`)**:
    - Scale: `1.0`
    - Opacity: `1.0`
    - Blur: `0.0` (razor sharp)
    - Color: high-contrast primary ink (or bright warm cream on rich ambient backdrop)
  - **Adjacent (`|index - activeIndex| == 1`)**:
    - Scale: `0.86`
    - Opacity: `0.45` (past line slightly dimmer at `0.38` so the upcoming line feels slightly more inviting)
    - Blur: `0.6` (disabled while user is manually scrolling!)
  - **Distant (`|index - activeIndex| >= 2`)**:
    - Scale: `0.78`
    - Opacity: `0.22`
    - Blur: `1.4` (disabled while user is manually scrolling!)
- **Viewport Edge Mask**: Wrap the scroll area in a vertical `ShaderMask` fading the top 14% and bottom 14% smoothly to transparent.
- **Typography & Wrapping**:
  - `TextAlign.center`, horizontal padding generous (`24–32dp` mobile, `48–80dp` theater).
  - Font size responsive: `24sp` (compact), `26sp` (right desktop pane), `34sp` (Theater Mode). Short phrases sit on 1 clean line; longer lines wrap gracefully onto 2 centered lines without clipping.
- **Performance Guardrail**: Apply `ImageFilter.blur` only to visible lines (within `±4` of `activeIndex`) and skip creating a blur layer when `sigma < 0.1` to maintain locked 60/120fps on Android and iOS.

**Interactivity**:
1. **Tap-to-Seek**: Every non-instrumental line is wrapped in a clean `InkWell` / `GestureDetector` with subtle press feedback. Tapping calls `audioManager.seek(Duration(milliseconds: line.startMs))`, triggers `HapticFeedback.selectionClick()`, immediately updates `activeIndex`, and cancels any manual-scroll hold.
2. **Manual Peek + Auto-Snap-Back**:
   - Wrap scroll view in `NotificationListener<ScrollNotification>`.
   - When `UserScrollNotification` fires (user drags/wheels), set `_isUserScrolling = true` (temporarily removes blur from all lines so the user can read ahead/behind clearly) and cancel any pending snap timer.
   - When scrolling stops, start a `Timer(const Duration(seconds: 3.5))` that resets `_isUserScrolling = false` and smoothly animates back to `activeIndex`.
   - Optionally show a subtle floating pill `"Sync to current"` if user scrolls far away, disappearing immediately on tap or auto-snap.
3. **Instrumental Interlude Dots**:
   - When `line.isInstrumental == true`, render 3 centered circular dots (`8dp` diameter, `8dp` gap).
   - While active, animate gentle staggered wave/breathing opacity & scale (`1800ms` repeating controller). When past or upcoming, collapse/dim gracefully (`AnimatedSize` + `AnimatedOpacity`) so interludes don't clutter the lyric flow.

### 7.2 `NowPlayingView` (`lib/ui/player/now_playing_view.dart`)
Designed as a reusable widget that works identically inside:
- Mobile full-screen modal sheet (`showModalBottomSheet` / custom route with drag-to-dismiss handle)
- Desktop Zone 3 (Right-hand persistent panel)
- Desktop Theater Mode (full-window overlay)

**Structure**:
1. **Ambient Backdrop**: `AmbientBackdrop` tinted by the playing track's parent collection palette.
2. **Top Header Bar**:
   - Mobile: drag handle + collapse chevron on left; compact `BookCoverCard(size: micro)` + Track Title + Scripture Reference in center; `[Lyrics | Cover]` segmented icon toggle + Favorite heart + Share icon on right.
   - Desktop Zone 3: adds a **Theater Mode** expand/collapse icon button (`Icons.open_in_full` / `Icons.close_fullscreen`).
3. **Center Stage (`Expanded`)**:
   - Defaults to **Lyrics mode** whenever `SyncedLyrics` is loaded for the active track version.
   - `AnimatedSwitcher` (`Duration(milliseconds: 350)`) switches between:
     - `SyncedLyricsView`
     - **Editorial Book-Cover View**: large `BookCoverCard(size: hero)`, centered `Newsreader` song title, scripture reference pill, and collection name.
   - **Missing Lyrics Fallback**: If `LyricsService.getLyricsForVersion(versionId)` returns `null`, automatically display the Editorial Book-Cover View and subtly disable/dim the Lyrics toggle with tooltip `"Synced lyrics coming soon"`.
4. **Bottom Transport Dock**:
   - `ProgressBar` styled with editorial track colors & tabular time labels.
   - Transport row: Loop Mode (`off` / `all` / `one`), Skip Previous, Hero Play/Pause circular tonal button (with smooth loading ring), Skip Next, and Favorite or Share action.

### 7.3 `MiniPlayerBar` (`lib/ui/player/mini_player_bar.dart`)
- Shown at the bottom of Compact & Medium layouts whenever `currentSongNotifier.value != null`.
- Elevated editorial card (`borderRadius: 16`, subtle border & shadow, bottom margin above safe area) containing:
  - Micro `BookCoverCard` (44×44)
  - Track title (1 line) + Scripture reference (1 line)
  - Play/Pause button + Skip Next button
  - 2px progress hairline along the bottom edge
- Tapping or swiping upward opens the full-screen `NowPlayingSheet`.

---

## 8. Phase 6 — Responsive App Shell & Album Screens

### 8.1 Responsive Breakpoints (`lib/ui/shell/adaptive_shell.dart`)
Use `LayoutBuilder` breakpoints:
- **Compact (`width < 720dp`)** — iOS & Android phones:
  - Standard stack navigation starting on `AlbumsHomeScreen` → pushes `AlbumDetailScreen`, `DownloadsScreen`, `SettingsScreen`.
  - Persistent `MiniPlayerBar` docked at the bottom of main browse screens; tapping opens `NowPlayingSheet`.
- **Medium (`720dp <= width < 1080dp`)** — iPad portrait / narrow desktop windows:
  - Left `NavigationRail` (Library, Favorites, Downloads, Settings) + Center browse pane + docked `MiniPlayerBar` opening `NowPlayingSheet`.
- **Expanded (`width >= 1080dp`)** — iPad landscape & macOS desktop:
  - **Persistent 3-Zone Layout**:
    - **Zone 1 (Left Sidebar, `232dp`)**: Scripture Songs serif wordmark, primary nav items (`Library`, `Favorites`, `Downloads`, `Settings`), divider, and quick-jump list of collections with mini color dots.
    - **Zone 2 (Center Stage, `Expanded`)**: Displays either the Album Grid (`Library`), selected `AlbumDetailView`, `FavoritesView`, `DownloadsView`, or `SettingsView`.
    - **Zone 3 (Right Now Playing & Lyrics Pane, `380–420dp`)**: Persistent live `NowPlayingView` showing the gliding lyrics and controls while browsing — or a calm editorial empty state if nothing is loaded yet.
    - **Theater Mode**: Clicking the expand button in Zone 3 animates `NowPlayingView` into a full-window stage (hiding Zones 1 & 2, increasing lyric font scale to `32–36sp`, with `Esc` key and button to exit).

### 8.2 `AlbumsHomeScreen` (`lib/ui/home/albums_home_screen.dart`)
- **Header (Mobile)**: Clean `SliverAppBar` with serif title `"Scripture Songs"` and subtle icon buttons for Downloads (with badge if downloading) and Settings.
- **Pinned Favorites Card**: Prominent horizontal editorial card above the album grid showing the warm terracotta Favorites emblem, `"Favorites"`, saved track count, and quick chevron/play action (hidden or shown as an inviting compact card when empty).
- **Albums Grid**: Responsive `SliverGrid` of `BookCoverCard`s (2 columns on mobile, 3–4 on tablet/desktop center pane). Below or overlaid cleanly on each card:
  - Book title & subtitle
  - Track count & subtle offline download status indicator (e.g., `"20 / 20 offline"` or subtle cloud icon).
- Tapping a book navigates to `AlbumDetailScreen` (mobile) or opens it in Zone 2 (desktop) **without stopping current audio**.

### 8.3 `AlbumDetailScreen` (`lib/ui/album/album_detail_screen.dart`)
- **Editorial Hero Header**:
  - `BookCoverCard(size: hero)` + serif collection title + subtitle + track count.
  - **Clean Download-First Action Row**:
    - If not all tracks downloaded: primary tonal/filled button `"Download Album"` (showing live overall progress e.g., `"Downloading 4 of 20…"` while active) alongside `"Play"` button (enabled when ≥1 track is downloaded).
    - If all tracks downloaded: primary `"Play Album"` button + subtle `"Offline Ready"` pill.
- **Tracklist**:
  - Numbered rows with generous vertical padding (`68–72dp`), clean horizontal dividers or subtle hover/active highlight tint.
  - Active playing track highlighted with the album's accent color and a subtle animated playing indicator (instead of generic blue highlight).
  - Trailing controls:
    - If `notDownloaded`: subtle cloud-download icon (tapping the row downloads and then immediately plays, matching existing download-first UX).
    - If `downloading`: circular progress indicator with percentage ring.
    - Favorite heart toggle (`Icons.favorite` / `Icons.favorite_border`).

---

## 9. Phase 7 — Cohesive Refresh of Secondary Screens

1. **Onboarding (`lib/ui/onboarding/onboarding_screen.dart`)**:
   - Warm parchment/charcoal background with subtle radial editorial glow.
   - Serif (`Newsreader`) headline typography for the 6 mission slides (preserving the exact existing text about BSB, free/open scripture, Suno & ElevenLabs).
   - Refined geometric/icon emblem badges, elongated pill progress indicators, crisp `FilledButton`, and centered max-width container (`520dp`) so it looks great on iPad & macOS too.
2. **Downloads (`lib/ui/downloads/downloads_screen.dart`)**:
   - Each collection shown as an editorial expandable card with a mini `BookCoverCard`, downloaded progress summary (`"14 of 20 downloaded"`), clean `"Download All"` and `"Delete All"` buttons, and styled track rows.
3. **Settings (`lib/ui/settings/settings_screen.dart`)**:
   - Clean grouped editorial sections:
     - **Appearance**: Inline `SegmentedButton<ThemeMode>` (Light / System / Dark) directly in the card (no extra popup dialog needed).
     - **About**: Dedicated row navigating to `AboutScreen` (moving About out of the old Drawer cleanly into Settings), plus app version display.
4. **About (`lib/ui/about/about_screen.dart`)**:
   - Editorial reading layout (centered max-width `640dp` on wide screens), `Newsreader` title, warm readable body copy (`height: 1.6`), styled Berean Standard Bible link, and refined copy-email button with snackbar/inline confirmation.

---

## 10. Suggested Execution Order & Verification Checklist

An implementing agent should execute in this order, verifying each milestone before moving on:

1. **Milestone 1 (Data & Tooling)**: Phase 1 (`lyrics_models.dart`, `lyrics_service.dart`, `book_cover_theme.dart`, offline fonts in `pubspec.yaml`) + Phase 2 (`tools/lyrics_sync/`).
   - *Verify*: `flutter analyze` passes; `python3 tools/lyrics_sync/server.py` serves catalog, streams cached MP3s with seeking, and saves valid JSON to `assets/lyrics/`.
2. **Milestone 2 (Lyrics Timing Pipeline)**: Phase 3 (download audio cache → run 2-song Gemini 4 Hydrogen benchmark → pass Calibration Gate → generate all 34 `assets/lyrics/<version_id>.json` files).
   - *Verify*: Every track version in `assets/catalog.json` has a valid, schema-checked JSON file in `assets/lyrics/` with ascending `startMs` and short, centered-friendly phrases.
3. **Milestone 3 (Design System & Core Player/Lyrics)**: Phase 4 (`AppTheme`, `BookCoverCard`, `AmbientBackdrop`) + Phase 5 (`SyncedLyricsView`, `NowPlayingView`, `MiniPlayerBar`) + `HomeManager` / `AudioManager` decoupling refactor.
   - *Verify*: Unit tests for `SyncedLyrics.activeIndexAt()`, `BookCoverTheme` deterministic fallback, and `HomeManager` browsing-while-playing isolation; widget tests for `SyncedLyricsView` tap-to-seek and missing-lyrics fallback.
4. **Milestone 4 (Responsive Shell & Full UI)**: Phase 6 (`AdaptiveShell` mobile/tablet/3-zone desktop + Theater Mode, `AlbumsHomeScreen`, `AlbumDetailScreen`) + Phase 7 (Onboarding, Downloads, Settings, About).
   - *Verify*:
     - `flutter analyze` and `flutter test` pass with zero warnings/errors.
     - Verify on **mobile viewport** (portrait), **iPad viewport**, and **macOS desktop window** (including resizing across breakpoints and toggling Theater Mode).
     - Verify Light and Dark themes across every screen.
     - Verify offline download-first flow (download single track, download full album, delete downloads, restart app to verify state restoration).
     - Verify synced lyrics UX: active line centered, smooth 2D glide up/shrink/fade/blur, tap-to-seek, manual scroll peek + 3.5s snap-back, interlude dots, cover-view toggle, and missing-lyrics fallback.
