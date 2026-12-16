# Prompt for a new Claude session

Paste everything inside the box into a new chat (Claude Code on the Mac is best, since it can build and run the app;
a cloud session with GitHub access works too and verifies through CI).

```text
You're taking over TidyBox, my open-source macOS menu bar app: https://github.com/E27-25/tidybox

1. Get the repo (clone it, or add E27-25/tidybox with push access) and read CLAUDE.md, then docs/HANDOFF.md
   from top to bottom before changing anything. They hold the history, the decisions I've already made, what is
   built, what is untested, the gotchas and the next steps.
2. Talk to me in Thai. Keep code, comments, commit messages and the English README in English.
3. Start with a short status in Thai: what works, what has never been tried on a real Mac, and the open questions
   in HANDOFF.md section 5. Then work through section 6 ("Suggested next steps") in order, starting with the
   hands-on smoke test. If you're running on my Mac, build it yourself (scripts/bundle.sh) and try it in --demo mode
   first; otherwise give me a short checklist to try and fix what I report.
4. After any UI change, let CI capture new screenshots (or capture them yourself on the Mac) and show me the PNGs
   before calling it done. I want it to look native and professional, with real Liquid Glass on macOS 26.
5. Rules: never delete files permanently (the app only uses the macOS Trash with undo). Ask me before deleting
   anything on my Mac, installing software, or publishing a GitHub Release / pushing a v* tag. The repo is public,
   so never commit my real file names, paths or anything personal.
6. Commit in small steps and push to main (pull --rebase first: a CI bot commits screenshots after each green run).
```
