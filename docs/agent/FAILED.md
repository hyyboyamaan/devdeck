# FAILED: failed tests and environment traps
Purpose: never repeat a failure in the same circumstances. Add an entry the moment something fails, not at session end. Before running any test or script command, check here. These rules do NOT mean "skip the test": they mean "change something before re-running".

## Entry format
### F-<nnn> <short title>
- Date / slice:
- What was run: exact command, working directory, timeout
- Symptom:
- Root cause: (confirmed | suspected)
- Resolution:
- Rule: "Do not <X> when <Y>; instead <Z>."

## Entries
### F-001 False "hang": timeout shorter than first-run AutoHotkey startup
- Date / slice: 2026-12-20 / P0-02
- What was run: `AutoHotkey64.exe tests\run.ahk` with a short shell timeout
- Symptom: the run appeared to hang, so the test file was split into two files while chasing a "bug"; the split was later reverted
- Root cause: confirmed by the agent: slow first AutoHotkey start exceeded the too-short timeout; not a code bug
- Resolution: reran with a longer timeout; tests passed
- Rule: "Do not restructure code or conclude a hang when an AutoHotkey run exceeds a short timeout; instead rerun with a timeout of at least 90 seconds first, and only investigate if it still hangs."

### F-002 Silent hang on unassigned global/function names in AHK v2 (`HasOwnProp(...)`, `A_Pid`)
- Date / slice: 2026-12-21 / P0-04
- What was run: `AutoHotkey64.exe /ErrorStdOut tests\run.ahk`
- Symptom: process hung indefinitely with empty stdout/stderr even with `/ErrorStdOut`
- Root cause: confirmed — calling `HasOwnProp(obj, prop)` as a global function (instead of `obj.HasOwnProp(prop)`) or referencing non-existent `A_Pid` (instead of `ProcessExist()`) triggers a GUI dialog/warning in AHK 2.0.34 that `/ErrorStdOut` does not redirect
- Resolution: use `obj.HasOwnProp(prop)` and `ProcessExist()`; also note `Chr(0)` returns `""` in AHK v2 (build UTF-16 double-NUL blocks in a `Buffer`, not a `String`)
- Rule: "Do not use `HasOwnProp(obj, prop)`, `A_Pid`, or `Chr(0)` in AHK v2; instead use `obj.HasOwnProp(prop)`, `ProcessExist()`, and `Buffer` for NUL-delimited data."
