# QRQ Trainer

A modern, native macOS trainer for **high-speed copying of amateur radio callsigns**. It's in the spirit of the
classic "Rufzeichen-Hören" trainers: callsigns are sent one at a time at real speed, and you copy each one in your head and type it.
Copy it right and the next one is faster. Miss it and the next one is slower. It's not a contest simulator: there's no QRM and no pile-ups,
just pure speed work.

Built with SwiftUI, Swift Charts and AVAudioEngine. Requires **macOS 14 Sonoma or later** and runs natively on Apple Silicon and Intel.

**[Download the latest release](https://github.com/welly/QRQTrainer/releases/latest/download/QRQ-Trainer.dmg)** · [Use it in your browser](https://g3ajm.radio/qrqtrainer/)

> The app isn't signed with an Apple Developer ID yet. On first launch, open it once, then go to
> **System Settings → Privacy & Security → Open Anyway**.

## Features

- **Adaptive speed.** Every correct copy raises the speed by a configurable percentage (4% by default); every miss lowers it.
- **Real-speed Morse.** Each callsign is rendered sample-accurately with raised-cosine keying. It stays clean up to 500 CPM (100 WPM), with no element jitter.
- **Scoring.** Points grow with the callsign's Morse length and the speed it was sent at. Each wrong character costs its share, a slow reaction costs a little (typing isn't counted against you), and each repeat (F6 / ⌘R) costs a quarter. Results show the maximum and gained points, your reaction time and the total time for each item.
- **Instant feedback.** You see what was sent next to what you typed, with each mistake highlighted.
- **Results.** A per-attempt speed chart, a full callsign table, and personal-best detection.
- **Insights.** Accuracy and instant recognition (ICR) for every character: which you copy instantly and which need work, your common mix-ups (e.g. 5 → H, with their Morse) and accuracy by speed. A copy is instant when it's correct and you type the first key within 1 second of the sound ending. **Practise these** switches Train to the Needs work mode, which drills your weakest characters.
- **History.** A sortable table with an inspector for each attempt, plus CSV export.
- **Callsigns.** A built-in generator that produces realistic calls from about 60 ITU prefix groups (optional /P, /M and foreign prefixes), or import real calls from Super Check Partial `MASTER.SCP` or any text file.
- **Trainer modes.** Besides callsigns: ham codes (Q codes, abbreviations, reports), common words, and random character groups of letters, numbers, symbols or any mix of them. Groups can have a fixed length or a variable min–max length, can be mixed or separated by class, and you can pick exactly which characters are used.
- **Farnsworth spacing.** Characters are sent at full speed with longer gaps between them, at an overall speed you choose as a percentage of the character speed.
- **Audio settings.** Pitch, optional per-call pitch variation, volume and edge shaping, plus a test tone.
- **Display.** Shows speed in CPM (the classic Rufz unit) or WPM (PARIS); 1 WPM = 5 CPM.
- **Keyboard-first.** `⌘↩` starts, `↩` submits, `F6`/`⌘R` repeats, `esc` ends the attempt. The sidebar collapses while you copy.

## Build & run

Open the package in Xcode (15 or later) and run the **QRQTrainer** scheme:

```bash
open Package.swift
```

Or from the command line:

```bash
swift run QRQTrainer
```

To build a double-clickable, universal `.app` in `build/`:

```bash
./scripts/build-app.sh
```

The app icon (`Resources/AppIcon.icns`) is drawn in code. After changing the design in `scripts/make-icon.swift`, regenerate it with:

```bash
swift scripts/make-icon.swift Resources/AppIcon-1024.png
```

Run the core unit tests:

```bash
./scripts/test.sh
```

With full Xcode installed, plain `swift test` works too; the script adds the framework paths that the Command Line Tools need for Swift Testing.

### Real callsigns

```bash
./scripts/fetch-master-scp.sh
```

Then go to **Settings → Callsigns → Import File…** and pick `~/Downloads/MASTER.SCP`.

## Web version

`web/` is a static page that runs QRQ Trainer in the browser, on phones as well as computers. The engine is the
Mac app's own (`QRQCore`, compiled to WebAssembly by the `QRQWeb` target): the same callsign generator, modes,
speed rules, scoring and Insights. The page plays the Morse on the browser's audio clock and times answers from
when the first tone is heard. It has Train (every mode, adaptive or fixed speed, Farnsworth, repeat with F6),
results with the speed chart and every item, Insights, History (with CSV export) and the same settings, including
importing a callsign list such as `MASTER.SCP`. Settings, history and the list are kept in the browser only.
It can be added to a phone's home screen and works offline once loaded.

Building it needs the swift.org toolchain and the matching Swift SDK for Wasm (Xcode's Swift can't build for
Wasm); `scripts/build-web.sh` says where to get them.

```bash
./scripts/build-web.sh                          # web/qrq.wasm
python3 -m http.server 8768 --directory web     # then open http://localhost:8768
node scripts/web-check.mjs [mode] [items]       # run a short attempt in Node, with timings
```

It is published at <https://g3ajm.radio/qrqtrainer/>. `./scripts/publish-web.sh` builds it and copies it into the G3AJM site (`../welly.github.io/qrqtrainer/`), stamped with
the commit so browsers don't mix new and cached files; then commit and push that repository. `web/qrq.wasm` is
build output and isn't committed.

## Project layout

| Path | What |
| --- | --- |
| `Sources/QRQCore/Morse.swift` | Morse table, PARIS timing, PCM synthesis |
| `Sources/QRQCore/Callsigns.swift` | Callsign generator, list parser, seeded RNG |
| `Sources/QRQCore/Scoring.swift` | Edit distance, mistake alignment, points |
| `Sources/QRQCore/TrainingSession.swift` | Attempt rules (speed adaptation, repeats) and records |
| `Sources/QRQCore/CharacterAnalysis.swift` | Per-character accuracy, instant recognition, mix-ups, focused drills |
| `Sources/QRQCore/History.swift` | JSON persistence and CSV export |
| `Sources/QRQTrainer/` | macOS app: audio player, models, SwiftUI views |
| `Sources/QRQWeb/` | The web version's WebAssembly entry points (QRQCore for the browser) |
| `web/` | The web version: page, service worker, manifest and icons |

`QRQCore` has no Apple-only dependencies, so the logic is unit-tested independently of the UI.

Data is stored in `~/Library/Application Support/QRQTrainer/`.

## Scoring

```
max points = morseUnits(item) × CPM / 100
points     = max points × max(0, 1 − errors / length) × max(0, 1 − 0.25 × repeats) × max(0.5, 1 − 0.03 × slow ms / 1000)
slow ms    = reaction + max(0, typing − 400 ms × length)
```

`errors` is the edit distance between what was sent and what you typed, so each wrong, missing or extra character
costs its share of the item (a five-character group keeps 80% of its points with one error). Any error still counts as a
miss: the speed drops, and it isn't counted as correct.

Each repeat (F6 / ⌘R) costs a quarter of the item's points: one repeat keeps 75%, two 50%, three 25%, four none. A
repeated item still doesn't raise the speed, and doesn't count as instantly recognised.

Times are measured from when the first tone is heard (allowing for output latency). The **reaction** is the time from
the end of the sound to the first key: how quickly you recognised it. **Typing** is from then (or from the end of the
sound, if you started during it) to Return; up to 400 ms per character of it is free, so long items aren't penalised for
taking longer to type, but pressing one key and then thinking doesn't help. Every 1000 ms of slow time costs 3% of the
points, and a correct copy always keeps at least half. The results show the reaction, and the total from the start of
the sound to Return (as RufzXP measures it).

Points are stored when an item is answered, so older attempts keep the points they scored under the rules of the time:
before 2026-11-24 each error cost 2 / length; before 2026-12-20 a repeated item scored 0 and all the time from the end of
the sound to Return counted. Attempts from before first-key timing show the time from the end of the sound to Return as
their reaction, and those from before response timing have no times and weren't penalised.

Best score, peak speed and the attempt count compare only attempts of the same kind (mode, lengths, characters,
Farnsworth, fixed speed, callsign source) and the same attempt length (50 is the classic); the Train screen names them above
the score tiles.

## Releasing

Push a version tag (or use **Actions → Release → Run workflow** and enter the version). The **Release** workflow tests,
builds a universal app, and attaches `QRQ-Trainer.dmg` and `QRQ-Trainer.zip` to a new GitHub Release:

```bash
git tag v1.2.0 && git push origin v1.2.0
```

To package locally after `./scripts/build-app.sh`, run `./scripts/package.sh`; the files go in `dist/`.

The Mac app is listed on the G3AJM page (`../welly.github.io/index.html`, <https://g3ajm.radio/>). `docs/` only holds a
redirect from the old website (g3ajm.radio/QRQTrainer/, still served by GitHub Pages from `/docs`) to that page.

## Not included

There is no connection to the official RufzXP International Toplist; that's a separate service run by the RufzXP authors.
Export your history as CSV if you want to share results.

## Licence

Copyright © 2026 Alastair Moore, G3AJM.

QRQ Trainer is free software: you can redistribute it and modify it under the terms of the GNU General
Public License as published by the Free Software Foundation, either version 3 of the License or
(at your option) any later version. It comes with no warranty. See [LICENSE](LICENSE) for the
full text.
