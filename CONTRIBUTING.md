# Contributing to TidyBox

Thanks for helping. A few things keep the project easy to work on.

## Setup

```bash
git clone https://github.com/E27-25/tidybox.git
cd tidybox
swift build
swift test
swift run TidyBox        # or scripts/bundle.sh && open build/TidyBox.app
```

You can also open `Package.swift` in Xcode. `swift run TidyBox --demo` uses sample files in a temporary folder.

New maintainers and AI agents: read [CLAUDE.md](CLAUDE.md) and [docs/HANDOFF.md](docs/HANDOFF.md) first.

## Ground rules

- **Never delete.** Anything that removes a file must go through `FileMover.trash`, which uses the macOS Trash and the undo journal.
- **Preview before moving.** Rules produce `PlannedMove`s first; only `FileMover.apply` touches the disk.
- **Logic goes in TidyCore, with a test.** `TidyCore` has no UI code, so it can be tested quickly. The app target should stay thin.
- Keep the minimum at macOS 14.

## Pull requests

- One change per pull request, with a short description of what and why.
- `swift build` and `swift test` must pass; CI runs both on macOS.
- For UI changes, add a screenshot. CI regenerates `docs/screenshots/` from demo data on every push to `main`
  (`TidyBox --screenshots <dir>`), so pull with `--rebase` before pushing.

## Ideas that would help

See the roadmap in the README. Good first issues: more file kinds in `FileKind`, more condition types in the rule editor, localization.
