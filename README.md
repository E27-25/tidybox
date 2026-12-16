# TidyBox

<img src="docs/icon.png" width="128" alt="TidyBox icon">

**A menu bar app that keeps Downloads and Desktop from piling up again.**

Most file organizers sort everything once and then stop. TidyBox is built around the habit instead:
a keyboard-first **Quick Sort** overlay you can summon from any app, rules that handle the boring cases
(always with a preview and an undo), a weekly ten-minute review with a streak to keep, and a learner that
notices how you sort and offers to turn it into a rule.

Free and open source (MIT). macOS 14 Sonoma or later; Liquid Glass on macOS 26 Tahoe. [ภาษาไทย](README.th.md)

> **Status: pre-release.** Everything builds and the core logic is unit tested on every push, and the screenshots
> below are captured from the real app on CI. It has not had much hands-on use yet, so expect rough edges.

![Quick Sort over the main window](docs/screenshots/quicksort.png)

## Quick Sort: press ⌥Space anywhere

A Spotlight-style glass panel with your waiting files, a preview, and every destination with its shortcut.
Sort a whole Downloads folder without touching the mouse; after each move the next file is selected.

| Key | Action |
|---|---|
| type | filter by name |
| ↑ ↓ | select a file |
| ⏎ | do what the matching rule suggests |
| ⌘1 … ⌘9 | move to destination 1–9 |
| ⌘0 | move to *To Decide* |
| ⌘⌫ | move to the Trash |
| ⌘Z | undo the last move |
| ⌘Y | Quick Look |
| ⌘O / ⌘R | open / show in Finder |
| ⇥ | switch between Inbox and To Decide |
| esc | clear the search, then close |

Record any shortcut you like in Settings › General (click the field, press the keys; ⌫ turns it off).
⌘Space belongs to Spotlight until you turn that off in System Settings › Keyboard › Keyboard Shortcuts;
⌃Space and ⌃⌥Space are refused because they switch keyboard languages.

## The main window

![Main window](docs/screenshots/board.png)

- **Sidebar like Finder.** *Inbox* (all watched folders, or one at a time), *To Decide*, and your destination folders.
  Drag files from the list, from Quick Sort or straight from Finder onto a folder or the Trash.
- **A real file list.** Sortable columns, multi-select, right-click menu, Space for Quick Look, ⌘1–9 to move,
  ⌘⌫ (or ⌫) to trash.
- **Inspector.** A Quick Look thumbnail, what your rules suggest for the selected file with a one-click button,
  and a *Move To* list with every shortcut.
- **Looks like Finder on macOS 26.** Liquid Glass sidebar and toolbar, a solid, easy-to-read file list;
  Quick Sort floats on real Liquid Glass.

| Dark mode | Menu bar |
|---|---|
| ![Dark mode](docs/screenshots/board-dark.png) | ![Menu bar panel](docs/screenshots/menubar.png) |

## Rules, undo and the weekly review

- **Rules with a preview.** *Run Rules* lists exactly what would move where, with a checkbox per file.
  Nothing moves until you confirm. Built in: installers older than 7 days go to the Trash, screenshots leave the
  Desktop, anything waiting 30 days goes to *To Decide*. Exact duplicates can go to the Trash too (the oldest copy stays).
- **Undo everything.** Every move is written to a journal, so ⌘Z works even after a restart.
  TidyBox never deletes: "Trash" means the macOS Trash, where *Put Back* still works.
- **Weekly review and streak.** Pick a day (Friday by default) and get a reminder. Clear *To Decide*,
  press *Finish Review*, keep the streak.
- **Learns from you.** Put three files with "invoice" in their name into the same folder and TidyBox offers to
  make that a rule. Say no and it won't ask again.
- **Optional autopilot.** Turn on *Tidy automatically* and rules run when new files arrive and once an hour.
- **Welcome window and open at login.** The first launch walks through folders and shortcuts and turns on
  *Open TidyBox at login* (Settings › General › Startup to change it).

![Rule preview](docs/screenshots/rule-preview.png)

## Install

### Download

Every CI run uploads `TidyBox.zip` as an artifact, and tagged releases attach it on the
[Releases](https://github.com/E27-25/tidybox/releases) page. The app is ad-hoc signed, not notarized,
so the first time macOS refuses to open it: right-click the app, choose **Open**, then **Open** again.

### Build from source

Needs Xcode 15 or later (Xcode 26 for Liquid Glass) on macOS 14+.

```bash
git clone https://github.com/E27-25/tidybox.git
cd tidybox
scripts/bundle.sh          # builds build/TidyBox.app and build/TidyBox.zip
open build/TidyBox.app
```

Move `build/TidyBox.app` to `/Applications` to keep it. For quick hacking, `swift run TidyBox --demo` starts it
with sample files in a temporary folder, so nothing of yours is touched.

### Permissions

macOS asks whether TidyBox may access Downloads, Desktop and Documents. TidyBox only reads the top level of the
folders you watch and only moves files you (or your rules) send somewhere. The global shortcut uses the Carbon
hot key API, so no Accessibility permission is needed.

## How it is organized

```
Sources/TidyCore     Pure logic, no UI: scanner, rule engine, mover + undo journal,
                     duplicate finder, drag learner, weekly review tracker, settings store
Sources/TidyBox      The SwiftUI app: menu bar panel, main window, Quick Sort overlay,
                     global hot key, rule preview, settings, demo data, screenshot harness
Tests/TidyCoreTests  Unit tests for everything in TidyCore
scripts/bundle.sh    Wraps the binary into TidyBox.app with an Info.plist and signs it ad hoc
docs/screenshots     Captured by CI from the real app (TidyBox --screenshots <dir>)
docs/mac-cleanup     The one-off cleanup scripts and organize-tool rules this project grew out of
```

Settings, rules and learned patterns live in `~/Library/Application Support/TidyBox/state.json`.
The undo journal is `journal.jsonl` next to it.

## Rules

A rule is a list of conditions (all must hold) and an action. The first enabled rule that matches decides.

| Condition | Example |
|---|---|
| `extensionIn` | `.pdf`, `.docx` |
| `kindIs` | image, document, archive, video, audio, installer, code, folder |
| `nameContains` | `invoice` (case-insensitive) |
| `nameMatches` | `^Screenshot` (regular expression) |
| `olderThanDays` | 30 (counted from when the file arrived on this Mac) |
| `inFolder` | `~/Desktop` |
| `isFolder` | true / false |

Actions: move to a destination folder, move to a path, or move to the Trash.
Create and edit rules in Settings › Rules (+ for a new one, double-click to edit). The editor covers every
condition and action and shows how many files in your Inbox the rule would pick up right now.
Learned rules come from the suggestion bar.

![Rule editor](docs/screenshots/rule-editor.png)

## Roadmap

- Optional on-device suggestions (Apple Intelligence / Ollama) for where a file should go
- Shortcuts actions ("Run TidyBox rules")
- Thai localization
- Signed and notarized builds, Homebrew cask

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
Agents and new maintainers: start with [CLAUDE.md](CLAUDE.md) and [docs/HANDOFF.md](docs/HANDOFF.md).

## License

MIT. See [LICENSE](LICENSE).
