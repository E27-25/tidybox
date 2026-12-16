# Mac cleanup plan (agreed draft, 14 Dec 2026)

The plan TidyBox grew out of. Summarised here so the history isn't lost; nothing personal is included.

**Constraint from the owner:** deleting files and installing software each need his explicit yes.

## Layout

- `~/Documents/01 Current work` — what he's working on now
- `~/Documents/02 Ongoing` — money, home, health, official papers
- `~/Documents/03 Reference` — manuals, articles, templates
- `~/Documents/04 Archive` — finished work
- `~/Downloads` is an **inbox**, sorted by type: Images, Documents, Archives, Videos, Audio, Installers
- `~/Downloads/_To Decide` — anything left in Downloads for 30+ days
- `~/Pictures/Screenshots` — screenshots never land on the Desktop
- The Desktop stays empty

## Rules

- `.dmg` / `.pkg` installers go to the Trash after 7 days (restorable)
- Exact duplicates: keep one, the rest go to the Trash (never permanent); Czkawka for whole-disk duplicate scans
- Not opened for over a year → `04 Archive`
- A 10-minute review every Friday: empty `_To Decide`

## Automation

organize-tool v3 with `organize-mac.yaml`, run by a Shortcuts folder automation (macOS Tahoe) on Downloads plus a
daily time-of-day automation.

## What happened

1. Survey: about 33k files / 24 GB in Downloads, 58k files / 56 GB on the Desktop, ~8 GB of exact duplicates
   (large ones confirmed by full hash).
2. A move list of 1,926 items was built, reviewed in a spreadsheet, and applied with `apply-cleanup.sh`
   (nothing deleted; duplicates and old installers went to `~/Downloads/_Trash review`).
3. The owner asked to put everything back; `undo-cleanup.sh` restored all 1,926 items and the empty folders were removed.
4. He then asked for an open-source app that builds the habit instead: TidyBox.
