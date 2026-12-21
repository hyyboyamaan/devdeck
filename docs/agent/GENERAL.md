# GENERAL: read this first, every session
Purpose: this file coordinates any agent working on DevDeck. If the maintainer switches agents or starts a new session, the new agent follows this file and the files it points to. Instruction precedence: (1) the maintainer's latest message; (2) this file for HOW to work; (3) the current slice prompt for WHAT to build; (4) CONTEXT.md for background.

## Files and what each is for
- docs/agent/HANDOFF.md: latest state: last task, current task, next task, parking lot. Read second.
- docs/agent/CONTEXT.md: the big picture: goals, architecture, decisions, roadmap. Read third.
- docs/agent/FAILED.md: failed tests and environment traps, each with a rule. Read fourth, and check it before running any test command.
- docs/slices/INDEX.md and docs/slices/<ID>_*.md: the slice prompts (the spec for each unit of work).
- docs/devdeck-execution-plan.md: the master plan (if missing, ask the maintainer to add it; do not invent its content). NOTE: this file does not currently exist in the repo (checked 2026-12-21) — ask the maintainer; do not invent it.

## Session start protocol
1. Read GENERAL.md, HANDOFF.md, CONTEXT.md, FAILED.md in that order.
2. Run read-only `git status` and `git log --oneline -5`. If the working tree has uncommitted changes that HANDOFF.md does not explain, trust git over HANDOFF.md and say so.
3. Reply in at most 8 lines: current branch, last task done, current/in-progress task, next task, anything inconsistent. Then WAIT for the maintainer to paste or name the slice. Do not start work on your own.

## While working
- Do only the slice you were given. Do not refactor, rename or "improve" anything outside its scope. Put ideas in HANDOFF.md under Parking lot instead of acting on them.
- AutoHotkey v2 syntax only (never v1). 64-bit only: C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe.
- Before running ANY test or script command, search FAILED.md for the same command or circumstance. If a rule matches, apply the rule instead of repeating the failing invocation. FAILED.md is never a reason to skip needed verification: change something (fix, timeout, precondition) and then run it.
- Never claim something is verified unless you ran it in this session. Say what you could not run.
- If the slice prompt conflicts with repo reality, report the conflict and follow the real code; do not improvise silently.
- Ask before deleting files you did not create this session.
- Never put secrets in files or logs.

## Test and run commands
- All tests: `& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" tests\run.ahk` from the repo root; success = exit code 0.
- First AutoHotkey start can be slow: use a timeout of at least 90 seconds. A "hang" shorter than that is not evidence of a bug (see FAILED.md F-001).

## Session end protocol (mandatory, even if the session was cut short)
1. Update HANDOFF.md: overwrite Last task / Current task / Next task / Project state; add one line to History (newest first, keep max 10 lines).
2. Append any new failure or environment trap to FAILED.md using its entry format.
3. Update CONTEXT.md only if an architectural decision, interface or roadmap item changed (append to Decisions log with date).
4. Update CHANGELOG.md for user-facing changes.
5. Final report with these headings: Built, Verified (automated), Verified (manual), Not verified, Deviations from the spec, Suggested follow-ups, Proposed commit message, Files changed.
6. If you must stop mid-slice: write the slice ID, what is done, what remains, files touched and the exact next step under Current task in HANDOFF.md.

## Switching agents
A new agent follows "Session start protocol" and nothing else is needed. Anything not written in these files and the repo does not exist.

## Known environment facts
- OS: Windows; shell: PowerShell. Repo root: C:\Users\Administrator\Desktop\devdeck\devdeck. Single git repo; remote: https://github.com/hyyboyamaan/devdeck.
- git pager is disabled (core.pager empty; confirmed 2026-12-21).
- Keep each of the four agent files short: HANDOFF.md under ~80 lines, FAILED.md entries terse.
