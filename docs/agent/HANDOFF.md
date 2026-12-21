# HANDOFF: latest state (overwrite the top sections at the end of every session)
Last updated: 2026-12-21 by session (P0-09 Win helpers — Phase 0 complete)

## Last completed task
P0-09 Win helpers (windows, monitors): complete, 54/54 tests passing (5 new P0-09 tests + 4 P0-08 + 5 P0-07 + 7 P0-06 + 7 P0-05 + 11 P0-04 + 15 P0-02). `core/WinGeom.ahk` (pure geometry) and `core/Win.ahk` (`Monitors`, `MonitorForWindow`, `GetFrameMargins`, `MoveTo`, `WaitFor`, `GetTopLevelFromPoint`, `GetClass`/`GetExe`/`GetTitle`).

## Current task
None in progress.

## Next task
P1-01 Shell integration hooks (cwd publishing, depends on P0-02) — start of Phase 1 (v0.1).

## Project state
- Done: P0-01..P0-09 (Phase 0 Foundation complete).
- Test command: `AutoHotkey64.exe /ErrorStdOut tests\run.ahk` (see GENERAL.md). Last known result: 54/54 PASS (7797 ms).
- Branch: main. Uncommitted changes: P0-04..P0-09 (`core/{Exec,ProcInfo,Fuzzy,Overlay,Registry,WinGeom,Win}.ahk`, `tests/P0-04..P0-09`, `tests/harness.ahk`, `tests/run.ahk`, `tests/manual/`, `CHANGELOG.md`, `docs/agent/`).
- Key files: `devdeck.ahk`, `core/{Log,Json,Config,Exec,ProcInfo,Fuzzy,Overlay,Registry,WinGeom,Win}.ahk`, `lib/JSON.ahk` (vendored), `tests/run.ahk`, `tests/harness.ahk`, `tests/P0-02..P0-09`.

## Do not touch
- `lib/JSON.ahk` (vendored third-party). Anything under `docs/slices/` (the specs).

## Parking lot (ideas and risks, NOT tasks: do not act without being asked)
- P0-02 unverified: real log rotation at the true ~1 MB threshold under %LOCALAPPDATA%, and global config under a real %APPDATA%.
- Config.GlobalPath is mutable for tests: decide later whether it should be an injectable seam.
- .gitattributes and CI to run tests: deferred to slice P7-05.
- docs/devdeck-execution-plan.md does not exist in the repo (checked 2026-12-21) — maintainer to add it or confirm it lives elsewhere.

## History (newest first, max 10 lines)
- 2026-12-21: P0-09 Win helpers done — `core/WinGeom.ahk` + `core/Win.ahk` + 5 tests; 54/54 pass; `state.json` updated. Phase 0 complete.
- 2026-12-21: P0-08 Registry & tray done — `core/Registry.ahk` + 4 tests + `registry_hello_demo.ahk`; 49/49 pass; `state.json` updated.
- 2026-12-21: P0-07 Overlay shell done — `core/Overlay.ahk` + 5 tests + `overlay_demo.ahk`; 45/45 pass; `state.json` updated.
- 2026-12-21: P0-06 Fuzzy matcher done — `core/Fuzzy.ahk` + 7 tests (5k benchmark 32 ms); 40/40 pass; `state.json` updated.
- 2026-12-21: P0-05 ProcInfo done — `core/ProcInfo.ahk` + 7 tests; 33/33 pass; `state.json` updated.
- 2026-12-21: P0-04 Exec done — fixed AHK v2 bugs in `core/Exec.ahk` and expanded `tests/P0-04_exec_test.ahk`; 26/26 pass.
- 2026-12-21: P0-03 test harness done — harness.ahk + run.ahk real implementation, P0-02 ported, 15 tests pass (committed `dedb62b`).
- 2026-12-21: docs/agent/ created (GENERAL, HANDOFF, FAILED, CONTEXT) — session 0 side quest; no code changes.
- 2026-12-21: P0-02 committed to main as c7b307b (Log, Json, Config, 10 tests) together with P0-01 bootstrap.
- 2026-12-20: P0-01 done (layout, entry point, tray icon).
