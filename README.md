# Pad

Need somewhere to park a snippet, a log line, or a half-written message, without opening a notes app and naming a file?

Pad is a tiny plain-text scratchpad for macOS. One window. Paste, edit, copy out. Whatever you leave in it is there next time you open it.

Perfect for scratch notes, text you are shuffling between apps, and the stuff you don't want to lose but don't want to file.

## Features

- Plain text only, so what you paste is what you copy
- Autosaves as you type, and picks up where you left off after a restart
- History: restore earlier versions after an accidental clear or paste-over
- Dark, light, or system appearance
- Optional always-on-top, visible across all spaces
- Optional translucent window
- Adjustable font size
- Find (Cmd-F) and undo/redo
- Remembers window position, size, and your settings across launches

## Getting Started

Install using brew, `$ brew install --cask finnigja/tap/pad`

Or grab the latest build from GitHub releases, unzip, & launch.

> **Note:** Pad is not signed or notarized (yet?). macOS Gatekeeper will block it on first launch. Brew will handle this for you, but you can run `xattr -cr /Applications/Pad.app` if you trust this packaging (with path matching where you've put the app). Alternatively, build from source for yourself as below.

## Usage

Launch Pad, type or paste, and `Cmd-Tab` back to it whenever you need it. There is nothing to save.

- **Cmd-K** to clear the pad (undoable)
- **Edit → Restore from History** to bring back an earlier version
- **View menu** to set appearance, always on top, translucency, and font size
- **Cmd-W** or **Cmd-Q** to quit. Your text stays saved.

| Shortcut | Action |
| --- | --- |
| Cmd-K | Clear |
| Cmd-F | Find |
| Cmd-plus / Cmd-minus / Cmd-0 | Bigger / smaller / actual size |
| Cmd-Opt-T | Toggle always on top |
| Cmd-Opt-U | Toggle translucent |

### Where your data lives

- Current text: `~/Library/Application Support/Pad/pad.txt`
- History: `~/Library/Application Support/Pad/history/`. Pad keeps the 50 newest snapshots. It takes one when the pad shrinks a lot (like after a clear), and at most every 10 minutes while you edit.

## Build

### Requirements

- macOS 13 (Ventura) or later
- Xcode 15 or later (to build from source)
- Swift 5.9 or later

### Create an app bundle

```bash
./Scripts/bundle.sh
```

This generates the app icon, compiles a release build, and creates `Pad.app`. Double-click to launch, drag to `/Applications`, etc.

### Run locally

```bash
swift run
```

## License

[MIT](LICENSE)
