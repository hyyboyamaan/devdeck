# HANDOFF: latest state (overwrite the top sections at the end of every session)
Last updated: 2026-12-21 by session (P1-04 Ports: data collection)

## Last completed task
P1-04 Ports: data collection: complete, 68/68 tests passing (3 new P1-04 tests + 65 prior tests). Delivered `modules/ports/Collector.ahk` (`GetExtendedTcpTable`/`GetExtendedUdpTable` IPv4+IPv6, PID start-time caching, cwd/parent/cmdline project attribution).

## Current task
None in progress.

## Next task
P1-05 Ports: module UI and actions (depends on P0-08, P1-04).

## Project state
- Done: P0-01..P0-09, P1-01..P1-04.
- Test command: `AutoHotkey64.exe /ErrorStdOut tests\run.ahk` (see GENERAL.md). Last known result: 68/68 PASS (11000 ms).
- Branch: main.

## Do not touch
- `lib/JSON.ahk` (vendored third-party). Anything under `docs/slices/` (the specs).

## History (newest first, max 10 lines)
- 2026-12-21: P1-04 Ports Collector done — `modules/ports/Collector.ahk` + 3 tests; 68/68 pass; `state.json` updated.
- 2026-12-21: P1-03 committed as `a213e3d` and pushed to `origin/main`; 65/65 pass.
- 2026-12-21: P1-02 committed as `a82cd9a` and pushed to `origin/main`; 62/62 pass.
- 2026-12-21: P1-01 committed as `d239ea3` and pushed to `origin/main`; 58/58 pass.
- 2026-12-21: Phase 0 committed as `969a5d3` and pushed to `origin/main`; 54/54 pass.
