# CONTEXT: the big picture
## What this is
DevDeck: an open-source (MIT) AutoHotkey v2, 64-bit-only, single-process Windows developer utility suite. Hotkey-summoned overlays share one UI shell, one context-detection engine, one process runner, one config system and one module registry. Each module is a thin plugin: provider(ctx) -> items, plus actions.

## Modules (final names)
Ports, CommandDeck, ClipForge (includes scratchpad utilities), GitPulse, Workspace, SnippetForge, LogTail, DocPeek. Apilet is deferred to after 1.0.

## Core primitives (built in Phase 0 and 1)
Overlay (UI), Registry (modules/hotkeys/tray), Config (Defaults < Global < Project), Log, Json, Fuzzy (matcher), Exec (hidden process runner with captured output), ProcInfo (PID -> exe, cmdline, parents, cwd), Win (monitors/DPI/window placement), ContextDetect (focused window -> shell PID, cwd, project root, editor, language), Shell (hook-published cwd).

## Key decisions
- AutoHotkey v2.0.x, 64-bit only; vendored third-party libraries in lib/ with licenses in THIRD_PARTY.md (confirmed present).
- Config is JSON (JSONC tolerated): global %APPDATA%\DevDeck\config.json, per-repo .devdeck.json. State and logs in %LOCALAPPDATA%\DevDeck\.
- No admin requirement; access-denied is handled gracefully. No telemetry, ever.
- Hardest problem: reliable working-directory detection. PowerShell's Set-Location does not change the process cwd, so the order is: shell-integration hook > reading the process's PEB > window-title parsing > none; always report the source.
- Tests use a custom minimal AHK harness (tests/harness.ahk) run by tests/run.ahk.

## Roadmap
Phase 0 foundation (P0-01..09); Phase 1 context engine + Ports (v0.1); Phase 2 CommandDeck (v0.2); Phase 3 ClipForge (v0.3); Phase 4 GitPulse + Workspace (v0.4); Phase 5 SnippetForge + LogTail (v0.5); Phase 6 DocPeek (v0.6); Phase 7 hardening and v1.0. Slice list: docs/slices/INDEX.md (confirmed, P0-01..P7-06 present). Master plan: docs/devdeck-execution-plan.md — currently MISSING from the repo (checked 2026-12-21); ask the maintainer, do not invent it.

## Working method
One slice per agent session; the maintainer commits and merges after checking tests. First real risk gate: after P0-05, P1-01 and P1-02, cwd detection is hand-tested in cmd, PowerShell (hooked), Git Bash and Windows Terminal.

## Decisions log (append: date, decision, reason)
- 2026-12-20: Scratchpad merged into ClipForge (overlap); Apilet deferred.
