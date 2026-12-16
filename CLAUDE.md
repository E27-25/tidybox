# CLAUDE.md: working on TidyBox

Read this first, then **docs/HANDOFF.md** (the full history, decisions, status and next steps).

## The project in one paragraph

TidyBox is an open-source (MIT) macOS menu bar app, written in SwiftUI, that keeps Downloads and Desktop tidy as a
habit rather than a one-off: a Spotlight-style **Quick Sort** overlay on a global shortcut (⌥Space), a Finder-style
main window, rules that always preview before moving and can always be undone, a weekly review with a streak, and a
learner that turns repeated drags into rule suggestions. The owner is **Watin Promfiy (GitHub `E27-25`)**.

## Talking to the owner

- **Reply in Thai.** Code, code comments, commit messages and the English README stay in English; `README.th.md` is Thai.
- The owner likes to **see the UI before it ships**: after a visual change, send the new `docs/screenshots/*.png`.
- He cares that it looks **professional and native** (he rejected a colourful "aurora" design) but also wants
  **real Liquid Glass / transparency** on macOS 26. Native structure + glass on floating surfaces is the agreed direction.
- He prefers **real macOS shortcuts** (⌘⌫ trash, ⌘Z undo, ⌘Y Quick Look, esc close…).

## Hard rules

1. **Never delete permanently.** In code, anything that removes a file goes through `FileMover.trash` (macOS Trash +
   undo journal). On the owner's Mac, do not delete files or install software without his explicit "yes" in chat.
2. **Preview before moving.** Rules produce `PlannedMove`s; only `FileMover.apply` touches the disk; every batch is undoable.
3. **The repo is public.** Never commit personal data: no real file lists, paths from his Mac, tokens or screenshots
   of his own files. Demo data only (`DemoData.swift`).
4. **Publishing a GitHub Release needs his explicit yes** (pushing a `v*` tag publishes one automatically).
5. Logic belongs in `TidyCore` with a unit test; the app target stays thin. Minimum macOS 14; Liquid Glass code must be
   guarded with `#if compiler(>=6.2)` **and** `if #available(macOS 26.0, *)` with a material fallback.

## Commands

```bash
swift build                      # debug build
swift test                       # 18 unit tests for TidyCore
swift run TidyBox --demo         # run with sample files in a temp folder (touches nothing real)
scripts/bundle.sh                # build/TidyBox.app + build/TidyBox.zip (ad-hoc signed)
build/TidyBox.app/Contents/MacOS/TidyBox --screenshots /tmp/shots   # demo screenshots, then quits
```

## Verifying changes

- **On a Mac:** build, run with `--demo`, try it. Quick Sort: ⌥Space (only when not in `--screenshots` mode).
- **Without a Mac (cloud session):** there is no Swift toolchain to download (swift.org is blocked), so push and let CI
  build. CI (`.github/workflows/ci.yml`) builds and tests on `macos-26` and `macos-15`; on `macos-26` it also bundles
  the app, captures screenshots and commits them as `github-actions[bot]` with `[skip ci]`.
  - Always `git pull --rebase origin main` before pushing: the bot commits after every green run.
  - Compiler errors become check-run annotations, readable without a token:
    `curl -s https://api.github.com/repos/E27-25/tidybox/check-runs/<job id>/annotations`
    (job ids from `.../actions/runs/<run id>/jobs`).
  - Look at the PNGs in `docs/screenshots/` after the bot's commit before telling the owner a UI change is done.

## Map

```
Sources/TidyCore/   Models, Paths, InboxScanner, RuleEngine, FileMover (+Journal), DuplicateFinder,
                    DragLearner, ReviewTracker, AppState (+StateStore)
Sources/TidyBox/    TidyBoxApp (scenes, AppDelegate), AppModel (the single @MainActor model, AppModel.shared),
                    QuickSort (panel + controller + key handling), HotKey (Carbon global shortcut),
                    FolderWatcher, Notifier, DemoData, Screenshots (CI harness)
Sources/TidyBox/Views/  MainWindow (sidebar, table, inspector), QuickSortView, MenuContent (menu bar panel),
                    PreviewSheet, SettingsView, Theme (formatting, icons, glass helpers)
docs/HANDOFF.md     Everything else: history, decisions, status, gotchas, next steps
docs/mac-cleanup/   The one-off cleanup kit (organize-tool rules, apply/undo scripts) the app grew out of
```
