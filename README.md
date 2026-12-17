# Framelet

Framelet is a small, native macOS screenshot utility inspired by CleanShot X. It is independent and unaffiliated. Images stay on your Mac; there are no accounts, uploads, or third-party dependencies.

## Run from source

Requires macOS 14 or later and Xcode Command Line Tools with Swift 5.9 or later.

```sh
bash scripts/build-app.sh
open dist/Framelet.app
```

Look for the viewfinder icon in the menu bar. On the first capture, allow Framelet in **System Settings → Privacy & Security → Screen & System Audio Recording**, then quit and reopen it if macOS asks. No Accessibility permission is required.

| Action | Global shortcut |
| --- | --- |
| Select an area | ⌥⇧⌘1 |
| Select a window | ⌥⇧⌘2 |
| Capture the main display | ⌥⇧⌘3 |

The same actions are available in the menu even if another app has claimed a shortcut. Press Escape to cancel an area or window selection. The preview offers **Copy** and **Annotate**. In the editor, draw arrows, boxes, or freehand marks, then copy or save the result as a PNG. Use **Copy Text from Latest** in the menu for on-device text recognition. Framelet retains just the latest capture in memory, so save captures you want to keep.

Screen recording, scrolling capture, screenshot history, and cloud links are not included in this first version.

## Develop

```sh
swift run FrameletChecks
open -n dist/Framelet.app --args --demo
```

Demo mode opens the annotation editor on a synthetic image without accessing the screen. Add `--preview` after `--demo` to see the quick preview instead. Testing the real capture flow requires granting macOS permission in a logged-in desktop session.

MIT licensed.
