# Pad

A basic macOS text pad. One window, plain text, copy/paste freely. Your content persists across restarts.

## Behavior

- Autosaves 0.5 s after you stop typing, and on quit
- Content lives in `~/Library/Application Support/Pad/pad.txt`
- Remembers window position and size
- Cmd-K clears the pad (undoable)

## Build

Requires macOS 13+ and Swift 5.9+.

```bash
./Scripts/bundle.sh   # creates Pad.app
swift run             # or run directly
```
