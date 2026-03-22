# AI-iOS-App-90DayChallenge

My 90-day iOS + AI challenge. I'm giving updates every 2-3 days on my learning journey. By March 29, I will upload what I have to the App Store.

## About

SpeedUp is a SwiftUI iOS app that lets users pick videos from their Photos library, preview them at adjustable playback speeds, and export sped-up or slowed-down copies back to the Photos library.

## Tech Stack

- Swift / SwiftUI
- AVFoundation (AVPlayer, AVAssetExportSession)
- PhotosUI (Photos library picker)
- Xcode

## Features

- [x] Video picker with Photos library integration
- [x] Looping video preview with AVQueuePlayer
- [x] Adjustable playback speed (0.25x - 10x)
- [x] Speed preset buttons and slider
- [x] Video export with time-scaled composition
- [x] Save exported video back to Photos library
- [x] Loading spinner while video streams from Photos/iCloud
- [x] Loading indicator on Choose Video button
- [ ] Audio track in exports (currently silent)
- [ ] Real export progress bar
- [ ] User-facing error alerts
- [ ] Single smooth slider (replacing buttons + slider)

## How to Build

1. Open `SpeedUPSI.xcodeproj` in Xcode
2. Select an iOS Simulator or physical device
3. Build and run (Cmd + R)

No external dependencies or package managers required.

## Progress Log

### Day 1 — March 22, 2026

**What I built:**
- Ran a full project audit (found 3 dead state properties, 25 debug prints, 2 swallowed errors)
- Fixed loading indicator after picking a video — spinner now shows while video streams from Photos
- Fixed Choose Video button freeze — added async loading state so the button shows "Opening Library..." instead of appearing frozen
- Created a backlog system (`/backlog`) to track all known bugs and improvements
- Created a git workflow guide (`/git-guide`) for team collaboration practices

**What I learned:**
- SwiftUI batches state changes inside `Task {}` — if you set state A then immediately set state B, SwiftUI may only render B. Fix: set the first state synchronously before the Task.
- `ProgressView()` (no arguments) = indeterminate spinner. `ProgressView(value:total:)` = determinate progress bar.
- `try?` ignores errors silently — use it only when failure doesn't matter (like `Task.sleep`).
- Apple's PhotosPicker blocks the main thread on first open — you can't speed it up, but you can show feedback while it loads.
