# HANDOFF: latest state (overwrite the top sections at the end of every session)
Last updated: 2026-12-21 by session (P1-03 ContextDetect: editors and Explorer)

## Last completed task
P1-03 ContextDetect: editors and Explorer: complete, 65/65 tests passing (3 new P1-03 tests + 62 prior tests). Extended `core/ContextDetect.ahk` with VS Code (`ParseVsCodeTitle` + descendant integrated-terminal shell resolution), JetBrains (`ParseJetBrainsTitle`), Explorer (`Shell.Application` COM `Document.Folder.Self.Path`), and `LanguageFromPath` extension mapping.

## Current task
None in progress.

## Next task
P1-04 Ports: data collection (depends on P0-05).

## Project state
- Done: P0-01..P0-09 (`969a5d3`), P1-01 (`d239ea3`), P1-02 (`a82cd9a`), P1-03 (uncommitted).
- Test command: `AutoHotkey64.exe /ErrorStdOut tests\run.ahk` (see GENERAL.md). Last known result: 65/65 PASS (10235 ms).
- Branch: main. Uncommitted changes: P1-03 (`core/ContextDetect.ahk`, `tests/P1-03_context_editors_test.ahk`, `tests/run.ahk`, `tests/manual/P1-03.md`, `CHANGELOG.md`, `docs/agent/`).
- Key files: `devdeck.ahk`, `core/{Log,Json,Config,Exec,ProcInfo,Fuzzy,Overlay,Registry,WinGeom,Win,Shell,Uia,ContextDetect}.ahk`, `shell-integration/{pwsh.ps1,bash.sh,cmd-notes.md}`, `tests/run.ahk`.

## Do not touch
- `lib/JSON.ahk` (vendored third-party). Anything under `docs/slices/` (the specs).

## Parking lot (ideas and risks, NOT tasks: do not act without being asked)
- P0-02 unverified: real log rotation at the true ~1 MB threshold under %LOCALAPPDATA%, and global config under a real %APPDATA%.
- Config.GlobalPath is mutable for tests: decide later whether it should be an injectable seam.
- .gitattributes and CI to run tests: deferred to slice P7-05.
- docs/devdeck-execution-plan.md does not exist in the repo (checked 2026-12-21) — maintainer to add it or confirm it lives elsewhere.

## History (newest first, max 10 lines)
- 2026-12-21: P1-03 ContextDetect (editors & Explorer) done — VS Code, JetBrains, Explorer COM, `LanguageFromPath` + 3 tests; 65/65 pass; `state.json` updated.
- 2026-12-21: P1-02 committed as `a82cd9a` and pushed `main` (`d239ea3..a82cd9a`) to `origin`.
- 2026-12-21: P1-02 ContextDetect (terminals) done — `core/Uia.ahk` + `core/ContextDetect.ahk` + `Shell.ReadHookInfo` + 4 tests; 62/62 pass.
- 2026-12-21: P1-01 committed as `d239ea3` and pushed `main` (`c7b307b..d239ea3`) to `origin`.
- 2026-12-21: P1-01 Shell hooks done — `shell-integration/{pwsh.ps1,bash.sh,cmd-notes.md}` + `core/Shell.ahk` + 4 tests; 58/58 pass.
- 2026-12-21: Phase 0 committed to main as `969a5d3` (`P0-04..P0-09`).
- 2026-12-21: P0-09 Win helpers done — `core/WinGeom.ahk` + `core/Win.ahk` + 5 tests; 54/54 pass.
- 2026-12-21: P0-08 Registry & tray done — `core/Registry.ahk` + 4 tests; 49/49 pass.
- 2026-12-21: P0-07 Overlay shell done — `core/Overlay.ahk` + 5 tests + `overlay_demo.ahk`; 45/45 pass.
- 2026-12-21: P0-06 Fuzzy matcher done — `core/Fuzzy.ahk` + 7 tests (5k benchmark 32 ms); 40/40 pass.
