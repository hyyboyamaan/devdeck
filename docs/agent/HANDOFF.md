# HANDOFF: latest state (overwrite the top sections at the end of every session)
Last updated: 2026-12-21 by session (P1-01 Shell integration hooks)

## Last completed task
P1-01 Shell integration hooks (cwd publishing): complete, 58/54 -> 58/58 tests passing (4 new P1-01 tests + 54 Phase 0 tests). Delivered `shell-integration/pwsh.ps1`, `shell-integration/bash.sh`, `shell-integration/cmd-notes.md`, and `core/Shell.ahk` (`Shell.ReadHookCwd(pid)` with dead-PID and PID-reuse staleness checks via `ProcInfo` start time).

## Current task
None in progress.

## Next task
P1-02 ContextDetect: terminals (depends on P0-05, P1-01). Reminder: after P1-02, run the INDEX risk gate (manual cwd verification in cmd, hooked PowerShell, Git Bash, and Windows Terminal).

## Project state
- Done: P0-01..P0-09 (committed in `969a5d3`), P1-01 (uncommitted).
- Test command: `AutoHotkey64.exe /ErrorStdOut tests\run.ahk` (see GENERAL.md). Last known result: 58/58 PASS (9172 ms).
- Branch: main. Uncommitted changes: P1-01 (`core/Shell.ahk`, `shell-integration/{pwsh.ps1,bash.sh,cmd-notes.md}`, `tests/P1-01_shell_test.ahk`, `tests/run.ahk`, `tests/manual/P1-01.md`, `CHANGELOG.md`, `docs/agent/`).
- Key files: `devdeck.ahk`, `core/{Log,Json,Config,Exec,ProcInfo,Fuzzy,Overlay,Registry,WinGeom,Win,Shell}.ahk`, `shell-integration/{pwsh.ps1,bash.sh,cmd-notes.md}`, `tests/run.ahk`.

## Do not touch
- `lib/JSON.ahk` (vendored third-party). Anything under `docs/slices/` (the specs).

## Parking lot (ideas and risks, NOT tasks: do not act without being asked)
- P0-02 unverified: real log rotation at the true ~1 MB threshold under %LOCALAPPDATA%, and global config under a real %APPDATA%.
- Config.GlobalPath is mutable for tests: decide later whether it should be an injectable seam.
- .gitattributes and CI to run tests: deferred to slice P7-05.
- docs/devdeck-execution-plan.md does not exist in the repo (checked 2026-12-21) — maintainer to add it or confirm it lives elsewhere.

## History (newest first, max 10 lines)
- 2026-12-21: P1-01 Shell hooks done — `shell-integration/{pwsh.ps1,bash.sh,cmd-notes.md}` + `core/Shell.ahk` + 4 tests; 58/58 pass; `state.json` updated.
- 2026-12-21: Phase 0 committed to main as `969a5d3` (`P0-04..P0-09`).
- 2026-12-21: P0-09 Win helpers done — `core/WinGeom.ahk` + `core/Win.ahk` + 5 tests; 54/54 pass.
- 2026-12-21: P0-08 Registry & tray done — `core/Registry.ahk` + 4 tests; 49/49 pass.
- 2026-12-21: P0-07 Overlay shell done — `core/Overlay.ahk` + 5 tests + `overlay_demo.ahk`; 45/45 pass.
- 2026-12-21: P0-06 Fuzzy matcher done — `core/Fuzzy.ahk` + 7 tests (5k benchmark 32 ms); 40/40 pass.
- 2026-12-21: P0-05 ProcInfo done — `core/ProcInfo.ahk` + 7 tests; 33/33 pass.
- 2026-12-21: P0-04 Exec done — fixed AHK v2 bugs in `core/Exec.ahk` and expanded `tests/P0-04_exec_test.ahk`; 26/26 pass.
- 2026-12-21: P0-03 test harness done — harness.ahk + run.ahk real implementation, P0-02 ported, 15 tests pass (committed `dedb62b`).
- 2026-12-21: P0-02 committed to main as c7b307b (Log, Json, Config, 10 tests) together with P0-01 bootstrap.
