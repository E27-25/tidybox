# TidyBox handoff

Everything a new maintainer (human or Claude) needs to pick this up without the original conversation.
Written 17 December 2026. Read `CLAUDE.md` first for the short rules.

---

## 1. Owner and context

- **Owner:** Watin Promfiy, GitHub `E27-25`. Writes in Thai (often quickly, with typos); answer in Thai.
- **His Mac:** macOS 26 Tahoe.
- **Repo:** https://github.com/E27-25/tidybox, **public**, MIT, default branch `main`.
- **How this started.** He asked for help because his Mac was a mess: roughly 33k files / 24 GB in Downloads,
  58k files / 56 GB on Desktop (dozens of project folders), and about 8 GB of exact duplicates.
  A cleanup plan had been drafted with him on 14 Dec 2026 (see `docs/mac-cleanup/PLAN.md`). It was carried out
  (1,926 items moved, none deleted), then **fully undone at his request** the same day: he didn't like the result
  and wanted a tool instead. That tool is TidyBox.
- **What he asked for, in his words (translated):** "something that automates it, or that makes me more disciplined
  about managing files, with easy dragging", "make it open source", later "make it pretty, liquid glass / transparent",
  then "it doesn't look professional", then "transparent liquid glass, proper shortcuts like ⌘Space, an overlay to
  manage files".

## 2. Decisions already made (don't reopen without asking)

| Topic | Decision |
|---|---|
| Platform | Native SwiftUI menu bar app (`MenuBarExtra`), Swift package, macOS 14+ |
| v1 features | Inbox board with drag and drop · rules + undo · weekly review + streak · learns from drags |
| Name | TidyBox (repo `tidybox`) |
| App icon | `Resources/AppIcon.icns`, drawn by `scripts/make-icon.py` (blue squircle, inbox tray with documents); `docs/icon.png` for the README |
| Look | Native and professional (Finder/Mail structure, one accent colour). Liquid Glass on floating surfaces (Quick Sort, toasts, sidebar/toolbar via the system); content areas solid like Finder on Tahoe. The earlier colourful "aurora" design was rejected. |
| Main interaction | **Quick Sort** overlay on a global shortcut, keyboard-first |
| Default shortcut | **⌥Space**. ⌘Space is Spotlight's; ⌃Space switches Thai/English input, so it's deliberately not offered. |
| Safety | Never delete permanently. Trash = macOS Trash. Every move is journaled and undoable. Rules always preview first. |
| Licence | MIT, copyright Watin Promfiy |

## 3. What exists today

### Features (all built; see "Status" for what's verified)

- **Menu bar panel** (`MenuContent.swift`): inbox count, streak, top 5 waiting files (draggable), menu-style rows:
  Quick Sort, Open TidyBox ⌘O, Run Rules…, Weekly Review, Undo Last Move, Settings… ⌘,, Quit ⌘Q.
- **Quick Sort overlay** (`QuickSort.swift`, `Views/QuickSortView.swift`): non-activating floating `NSPanel`
  (Spotlight-style) in `NSGlassEffectView` on macOS 26, `NSVisualEffectView(.hudWindow)` before. Search field,
  Inbox / To Decide switch, file list, preview with the rule's suggestion, a 4-column grid of destinations with keys.
  Keys are handled by a local `NSEvent` monitor in `QuickSortController.handle(_:)`:
  ↑↓ select · ⏎ accept suggestion · ⌘⏎ open · ⌘1–9 destinations · ⌘0 To Decide · ⌘⌫ Trash · ⌘Z undo ·
  ⌘Y Quick Look · ⌘O open · ⌘R reveal · ⌘W close · ⇥ switch scope · esc clear search, then close.
  Closes when it loses key (except while Quick Look is open). After each move the next file is selected.
- **Global shortcut** (`HotKey.swift`, `TidyCore/Shortcut.swift`): Carbon `RegisterEventHotKey` (no Accessibility
  permission). Any shortcut can be recorded in Settings › General (`ShortcutRecorder`: esc cancels, ⌫ turns it off,
  Reset → ⌥Space). ⌃Space / ⌃⌥Space are refused (input sources); ⌘Space and ⌥⌘Space get a warning. Stored as JSON in
  `UserDefaults` key `quickSortShortcut` (empty data = off); the old preset key `quickSortHotKey` is migrated once.
  A failed registration shows "Another app is using this shortcut". Not registered in `--screenshots` mode.
- **Welcome window** (`Views/SetupView.swift`, `SetupWindow`): shown on launch while `settings.setupCompleted` is
  false. Three pages: features, watched + destination folders, shortcuts + *Open at login* (on by default) +
  "save screenshots to ~/Pictures/Screenshots" (writes `com.apple.screencapture location` only when clicked).
  Closing it counts as done. Reopen from Settings › General › Show Welcome Window…. `--demo --setup` shows it.
- **Open at login** (`LoginItem.swift`): `SMAppService.mainApp`; only for the bundled .app; Settings shows a
  *Open Login Items…* button when macOS needs approval. Demo mode only pretends.
- **Rule editor** (`Views/RuleEditor.swift`, `TidyCore/RuleEditing.swift`): Mail-style sheet with one row per
  condition (every `Condition` case), the action (a destination, another folder, or the Trash), a live count of
  matching Inbox items, and validation (`Rule.problem`). Opened from Settings › Rules (+, double-click, Edit…).
- **Main window** (`Views/MainWindow.swift`): `NavigationSplitView` with
  - sidebar: Inbox (All Items + each watched folder, with counts), Review (To Decide), Folders (destinations,
    drop targets, context menu), Trash (drop target), Add Folder…, and a weekly-review card at the bottom;
  - a sortable `Table` (Name, Date Added, Size, Kind), multi-select, context menu, double-click opens,
    Space Quick Look, digits 1–9 move, ⌫ trash, rows draggable;
  - suggestion bar ("Make this a rule?"), review bar while reviewing, status bar, undo toast;
  - inspector: Quick Look thumbnail, Suggested card with one-click move, Move To list
    (buttons carry ⌘1–9, ⌘0, ⌘⌫ shortcuts), Information grid, Open / Show in Finder;
  - toolbar: Quick Sort, Undo, Run Rules, inspector toggle, search;
  - Finder-on-Tahoe look (owner's choice, 17 Dec 2026): glass sidebar/toolbar from the system, solid table and
    inspector. The old "translucent main window" setting (wallpaper blur behind everything) was removed.
- **Rule preview sheet** (`PreviewSheet.swift`): table with checkboxes, rule reason, destination; Cancel / Move N Items.
- **Settings** (`SettingsView.swift`): Folders (bordered list, rename inline, reorder, +/−), Rules (enable, reorder,
  remove, add a "name contains → folder" rule), General (Quick Sort shortcut, translucency, autopilot, duplicates,
  review day/time, notifications, watched folders, To Decide path, reveal state file).
- **Core** (`TidyCore`): scanner (top level only; skips hidden and partial downloads), rule engine (first enabled
  match wins; ages from creation date), mover with JSONL journal and batch undo, duplicate finder (size then SHA-256,
  keeps the oldest), drag learner (3 same-word or 5 same-extension drags, ≥80% to one folder), ISO-week review streak,
  `AppState` persisted to `~/Library/Application Support/TidyBox/state.json` (unknown keys tolerated, a corrupt file is
  set aside, not overwritten).
- **Defaults:** watched `~/Downloads`, `~/Desktop`; destinations `~/Documents/01 Current work`, `02 Ongoing`,
  `03 Reference`, `04 Archive`, Pictures; To Decide `~/Downloads/_To Decide`; built-in rules: installers > 7 days →
  Trash, Desktop screenshots → `~/Pictures/Screenshots`, anything > 30 days → To Decide. Review Friday 17:00.
- **Demo mode** (`--demo`, `TIDYBOX_DEMO=1`, or `--screenshots`): sample files in a temp folder
  `TidyBoxDemo-xxxx`, demo buckets (Projects, Study, Finance, Reference, Archive, Pictures, To Decide), a 3-week streak,
  3 learned "invoice" drags. Never touches real folders.

### Build, CI and screenshots

- No Xcode project; it's a Swift package. `scripts/bundle.sh` wraps the release binary into `TidyBox.app`
  (bundle id `io.github.e27-25.tidybox`, `LSUIElement`, ad-hoc signature) and zips it.
- CI (`.github/workflows/ci.yml`), on push/PR/tags: matrix `macos-26` (Xcode 26, Liquid Glass) and `macos-15`
  (fallback). Build → test → bundle. On `macos-26` only: upload artifact `TidyBox-app`, run the screenshot harness,
  commit `docs/screenshots` as `github-actions[bot]` with `[skip ci]`, and on `v*` tags publish a GitHub Release with
  `TidyBox.zip` (softprops/action-gh-release).
- Screenshot harness (`Screenshots.swift`): `TidyBox --screenshots <dir>` opens each screen as a real window,
  captures it with `/usr/sbin/screencapture -R`, falls back to offscreen rendering, then exits.
  On CI only (`CI=true`) it sets the Sonoma desktop picture. The workflow turns **off Reduce Transparency** first
  (GitHub's Macs ship with it on, which made all glass look opaque) and passes `-AppleShowScrollBars WhenScrolling`.
  The CI screen is 1024×768, so windows are at most 1000 px wide.
- The original sessions had **no local Swift toolchain** (download.swift.org blocked), so every compile was checked
  by CI. If you are on a Mac, build locally; it's much faster.

## 4. Status: what's verified and what isn't

**Verified on CI:** builds on macOS 26 and 15; 18 unit tests pass; every screen renders (see `docs/screenshots/`).

**Never tried by a human on a real Mac yet.** Most likely to need fixes:

1. ⌥Space opens Quick Sort from another app, and typing goes into its search field (non-activating panel + local
   key monitor; keyboard focus in an inactive accessory app is the usual trouble spot).
2. Quick Sort closes on click-outside but not while Quick Look is up; Quick Look from the panel at all.
3. Dragging from the table / Quick Sort onto sidebar folders, Quick Sort chips, and Finder.
4. Digit and ⌫ keys on the main table (`onKeyPress` on a `Table`); ⌘1–9 via the inspector buttons
   (only work while the inspector shows a selection).
5. First-run folder permission prompts for Downloads / Desktop / Documents; folder watching; hourly timer.
6. Notifications (need the bundled app, not `swift run`).
7. Changing the shortcut in Settings re-registers it; ⌘Space when Spotlight's shortcut is off.
8. Undo after relaunch; duplicates going to Trash with *Put Back* working.
9. Welcome window on a fresh state file; *Open at login* actually registering (and the approval prompt);
   the screenshot-location button.
10. Shortcut recorder: recording while the old shortcut is active, conflicts, a Thai keyboard layout.
11. Rule editor: pickers, Other Folder…, saving, the live match count.

## 5. Waiting on the owner

- **Release v0.1.0?** Asked twice, no answer yet. Publishing = `git tag v0.1.0 && git push origin v0.1.0`
  (CI then builds and publishes the Release). **Needs his explicit yes.**
- **`~/Documents/Mac Cleanup` on his Mac:** the folder from the original cleanup (move list with his real file names,
  scripts, rules, undo log, plus a hidden helper file `.isdir.txt`). Asked whether to delete it; no answer.
  Do not delete without a yes. Its move list is deliberately **not** in this public repo.
- A spreadsheet of that move list exists as an artifact in his *other* Claude account; it isn't reachable from here
  and isn't needed.

## 6. Suggested next steps, in order

1. **Hands-on smoke test** with the owner (or yourself if you run on his Mac): install the CI artifact or
   `scripts/bundle.sh`, go through the list in §4, fix what breaks. Start in `--demo` mode, then real folders.
2. Ask about **v0.1.0** once the smoke test passes.
3. ~~Launch at login~~, ~~first-run setup~~, ~~custom shortcut recorder~~, ~~rule editor~~: built
   17 Dec 2026, verified on CI only (see §4 items 9–11).
7. **Thai localization** (String Catalog) — the owner is Thai.
8. Notarized builds + Homebrew cask (needs an Apple Developer account: ask first).
9. Ideas parked: on-device suggestions (Apple Intelligence / Ollama), Shortcuts actions, per-folder stats.

## 7. Gotchas learned the hard way

- `quickLookPreview` needs `import QuickLook`.
- `NSGlassEffectView` / `.glassEffect` only exist with Xcode 26: wrap in `#if compiler(>=6.2)` and
  `if #available(macOS 26.0, *)`. macos-15 CI catches mistakes.
- Match optional enum payloads as `.inbox(.none)` / `.inbox(.some(let p))`, not `nil` / `let p?`, to keep
  `switch` exhaustiveness obvious.
- `TableColumnBuilder` has no `if`; to hide a column, remove it.
- Compare file URLs by `.standardizedFileURL.path` (trailing slashes break `==`).
- `FileHandle.read(upToCount:)` returns `nil` at EOF — loops must handle it.
- Screenshot windows use `NSHostingController` with `sceneBridgingOptions = .all` so the SwiftUI toolbar appears;
  `navigationTitle` is not bridged there, so the harness sets `window.title` itself.
- C callbacks (Carbon hot key, `NSEvent` monitors) hop to the main actor with `Task { @MainActor in … }` or
  `MainActor.assumeIsolated`.
- `SidebarRow`, `MoveRow`, etc. have `@State private` members, so their memberwise inits are file-private:
  construct them in the same file.
- The bot pushes after every green run on `main`: pull with rebase before you push.

## 8. Conventions

- Small commits with a clear subject; English.
- UI change → let CI capture screenshots → look at them → show the owner.
- New logic → `TidyCore` + a test in `Tests/TidyCoreTests`.
- Keep wording plain and native (Finder/Mail vocabulary, title-case buttons).

## 9. The prompt the owner can paste into a new Claude session

See `docs/HANDOFF_PROMPT.md`.
