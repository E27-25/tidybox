# TidyBox

**A menu bar app that keeps Downloads and Desktop from piling up again.**

Most file organizers sort everything once and then stop. TidyBox is built around the habit instead:
a board where clearing your inbox takes one drag per file, rules that handle the boring cases,
a weekly ten-minute review with a streak to keep, and a learner that notices how you sort and
offers to turn it into a rule.

Free and open source (MIT). macOS 14 Sonoma or later. [ภาษาไทย](README.th.md)

## What it does

- **Inbox board.** Everything at the top level of your watched folders (Downloads and Desktop by default) shows up as a list. Drag a file onto a destination folder, or select it and press **1–9**. **Space** previews with Quick Look, **Delete** sends it to the Trash, **⌘Z** undoes.
- **Drop from Finder too.** The destination tiles accept files dragged straight from Finder.
- **Rules with a preview.** *Run rules* shows exactly what would move and where, with a checkbox per file. Nothing moves until you press Apply. Built-in rules: installers older than 7 days go to the Trash, screenshots leave the Desktop, anything waiting 30 days goes to *To Decide*. Exact duplicates can go to the Trash too (the oldest copy stays).
- **Undo everything.** Every move is written to a journal. Undo puts the last batch back, even after a restart. TidyBox never deletes: "Trash" means the macOS Trash, where *Put Back* still works.
- **Weekly review and streak.** Pick a day (Friday by default) and get a reminder. The review shows what's in *To Decide*; clear it, press *Finish review*, keep the streak. The menu bar icon changes when a review is due.
- **Learns from your drags.** Put three files with "invoice" in their name into the same folder and TidyBox asks whether to make that a rule. Say no and it won't ask again.
- **Optional autopilot.** Turn on *Tidy automatically* and rules run when new files arrive and once an hour, with an Undo in the toast.

## Install

### Build from source (recommended for now)

Needs Xcode 15 or later (or the Swift 5.9+ toolchain) on macOS 14+.

```bash
git clone https://github.com/E27-25/tidybox.git
cd tidybox
scripts/bundle.sh          # builds build/TidyBox.app
open build/TidyBox.app
```

Move `build/TidyBox.app` to `/Applications` to keep it. For quick hacking, `swift run TidyBox` also works (no notifications without the app bundle).

### Download

Each tagged release has a `TidyBox.zip` on the [Releases](https://github.com/E27-25/tidybox/releases) page, and every CI run uploads one as an artifact. The app is ad-hoc signed, not notarized, so the first time macOS will refuse to open it: right-click the app, choose **Open**, then **Open** again.

### Permissions

On first use macOS asks whether TidyBox may access Downloads, Desktop and Documents. TidyBox only reads the top level of the folders you watch and only moves files you (or your rules) send somewhere.

## How it is organized

```
Sources/TidyCore     Pure logic, no UI: scanner, rule engine, mover + undo journal,
                     duplicate finder, drag learner, weekly review tracker, settings store
Sources/TidyBox      The SwiftUI app: menu bar extra, board window, rule preview, settings
Tests/TidyCoreTests  Unit tests for everything in TidyCore
scripts/bundle.sh    Wraps the binary into TidyBox.app with an Info.plist and signs it ad hoc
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
You can add simple rules in Settings → Rules, accept learned ones from the board, or edit `state.json` for anything fancier.

## Roadmap

- Rule editor with all conditions in the UI
- Optional on-device suggestions (Apple Intelligence / Ollama) for where a file should go
- Per-folder stats: what piles up where, and how fast
- Shortcuts actions ("Run TidyBox rules") for people who automate with Shortcuts
- Signed and notarized builds, Homebrew cask

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).
