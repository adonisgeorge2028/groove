# Groove — a Needle-style music island for Mac (v0.3)

Works with Spotify and Apple Music (the Music app). No account, no sign-in.
Runs on Intel and Apple silicon, macOS 14+.

## What's in v0.1
- **Island** at the top of the screen. Hover to expand: artwork, title, artist, current lyric, progress, play/pause/skip.
- **Synced lyrics** from LRCLIB (free, public).
- **Desktop overlay** behind your windows: lyrics in the album's colour, five styles (Big words, Terminal, Lens, Stars, Aura), and a spinning record.
- **Volume slider** in the island, and a **listening diary** (menu bar > Open listening diary).
- **Menu bar item** (record icon) to toggle each part and switch lyric style.

## Get the .dmg
**On your Mac:** `./make_dmg.sh` creates `Groove.dmg`. Open it and drag Groove to Applications.
**Without Xcode:** push this folder to a GitHub repo. The included workflow builds `Groove.dmg` on GitHub's Macs
(Actions tab > Build DMG > Artifacts). Download, open, drag to Applications.
First launch: right-click Groove > Open (the app is ad-hoc signed, not notarized).

## Build and run (on your MacBook Air)
1. Install Xcode from the App Store (or just the Command Line Tools: `xcode-select --install`).
2. In Terminal:
   ```
   cd path/to/Groove
   ./build_app.sh
   open Groove.app
   ```
3. Start a song in Spotify or Music. macOS asks to let Groove control them: click OK.
   (If you missed it: System Settings > Privacy & Security > Automation.)

Prefer Xcode? File > Open the `Groove` folder (it's a Swift package), then press Run.

## Roadmap (the rest of Needle's features)
| Feature | Status |
|---|---|
| Island, lyrics, desktop record | v0.1 (done) |
| More lyric styles (Stars, Lens, Aura), volume, diary | v0.2 (done) |
| Lock screen player | hard: macOS blocks normal apps; needs a research spike |
| Live wallpapers that react to the beat | later (Metal + audio capture) |
| Beat Glow around the screen | later |
| AirPods battery in the island | later (IOBluetooth) |
| Volume / brightness sliders, weather | later |
| Listening diary, clock faces | later |

Note: this is written from scratch and was not compiled on a Mac before you got it,
so expect a compile error or two. Paste any error into the chat and it gets fixed fast.

## v0.3 changes
- Smoother island (fixed window, background AppleScript polling, no blur-heavy effects).
- Two-colour palette from the album cover, used on the island, lyrics and desktop wash.
- New default lyric style: Apple-Music-style scrolling lyrics on the desktop.
- Beat Glow: coloured edge lights that pulse with the music (menu bar > Beat Glow). Needs Screen Recording permission; audio is analysed in memory only. Quit and reopen Groove after granting it.
- App icon.
