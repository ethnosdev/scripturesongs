# Changelog

## 1.3.1 - 2026-12-24

- Attempted fix for black screen on Android after restart.

## 1.3.0 - 2026-12-23

- Added the 1 John album (8 tracks)
- Redesigned the app with a new editorial UI and adaptive layouts
- Added synced scrolling lyrics for all 34 tracks
- Added the Lyrics Sync Studio tool and guide for adding synced songs
- Added an option to open the current song's passage in the BSB app
- Kept the screen awake while viewing lyrics
- Added smooth fade-in and fade-out when playing and pausing
- Added a copy email button on the About screen
- Fixed lyric sync timing and mobile layout padding
- Migrated to `material_ui` and Swift Package Manager on iOS and macOS, and upgraded Gradle/AGP/Kotlin

## 1.2.0 - 2026-04-10

- Added the Jude album (6 tracks) with a JSON-based song catalog
- Added an onboarding screen for new users
- Added a download manager and Downloads screen with "Download All" and delete confirmation
- Added automatic saving and restoring of playback state
- Added a migration service for upgrading from earlier versions
- Added connection error messages and safe handling when deleting a playing song
- Added notification permission support for playback controls
- Improved Settings layout and long song title scaling in the player

## 1.1.0 - 2026-01-31

- Switched to an offline-first app with downloadable songs
- Added collections support and a navigation drawer
- Added Favorites to save preferred songs
- Added save and share options for audio files
- Updated launcher icons and Android release configuration

## 1.0.1 - 2026-01-21

- Added audio caching, downloading, and sharing
- Added a three-dot menu for Settings and About
- Updated the About screen, app icon, and launch screen
- Added a privacy policy
- Fixed audio playback issues

## 1.0.0 - 2026-01-20

- Initial release with 20 Philippians songs, audio playback, Settings, and About screens
