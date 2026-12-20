# SLICE P0-07: Overlay shell (UI)

**Goal:** Implement slice P0-07 ("Overlay shell (UI)", PHASE 0 — Foundation (target release: none, internal)) of the DevDeck AutoHotkey v2 project so that every acceptance criterion in <slice_spec> is met and verified, touching nothing outside this slice's scope.

<project_context>
DevDeck is a single-process AutoHotkey v2 application for Windows 10/11 providing hotkey-summoned developer overlays (Ports, CommandDeck, ClipForge, GitPulse, Workspace, SnippetForge, LogTail, DocPeek) that share one UI shell (Overlay), one context-detection engine (ContextDetect + ProcInfo), one process runner (Exec), one config system and one module registry. Every module is a thin plugin: provider(ctx) -> items, plus actions. It will be open-sourced on GitHub (MIT), so code quality, tests and docs matter.

- **Language/runtime:** AutoHotkey **v2.0.x**, 64-bit only (`AutoHotkey64.exe`). Every file starts with or inherits `#Requires AutoHotkey v2.0` and the main script enforces 64-bit (`A_PtrSize = 8`, otherwise show a message and exit).
- **Single process, single main script** (`devdeck.ahk`) that `#Include`s everything. Modules live in `modules/<name>/`.
- **Vendored third-party libraries** in `/lib` with their licenses recorded in `THIRD_PARTY.md`. Use well-known v2 libraries and do not hand-write what exists:
  - JSON: a maintained v2 JSON library (for example thqby's `JSON.ahk` or G33kDude's `cJson`); the choice is made in slice P0-02 and wrapped behind `core/Json.ahk` so it can be swapped.
  - UI Automation: Descolada's `UIA-v2` (only where required; keep isolated in `core/Uia.ahk`).
  - WebView2: thqby's `WebView2.ahk` (only for DocPeek; late phase).
- **Config format:** JSON (JSONC comments tolerated where noted). Global config at `%APPDATA%\DevDeck\config.json`; per-repo override at `<repoRoot>\.devdeck.json`.
- **State/log dir:** `%LOCALAPPDATA%\DevDeck\` (logs, caches, per-PID cwd files, history).
- **License:** MIT.
- **Testing:** custom minimal harness in AHK v2 (no external framework); tests print to stdout and exit non-zero on failure; runnable from a terminal with `AutoHotkey64.exe tests\run.ahk`.
- **No admin requirement.** Elevated-process access is best-effort with graceful degradation; an optional "run elevated" config flag exists.
- **Windows support:** Windows 10 22H2+ and Windows 11. Windows Terminal, VS Code, cmd, PowerShell 5/7, Git Bash are the first-class targets.
</project_context>

<repo_layout>
```
devdeck/
  devdeck.ahk                 ; entry point
  core/
    Overlay.ahk  Registry.ahk  Config.ahk  Log.ahk  Json.ahk  Fuzzy.ahk
    ProcInfo.ahk  Exec.ahk  ContextDetect.ahk  Uia.ahk  Shell.ahk  Clip.ahk  Win.ahk
  modules/
    ports/  commanddeck/  clipforge/  gitpulse/  workspace/  snippetforge/  logtail/  docpeek/
  shell-integration/
    pwsh.ps1  bash.sh  cmd-notes.md   ; prompt hooks that publish cwd
  lib/                        ; vendored third-party (+ licenses)
  tests/
    run.ahk  harness.ahk  fixtures/  <area>_test.ahk
  docs/
    architecture.md  writing-a-module.md  writing-a-transform.md  cwd-detection.md
  README.md  LICENSE  THIRD_PARTY.md  CHANGELOG.md  CONTRIBUTING.md
  .github/ (issue templates, release workflow added late)
```
</repo_layout>

<dependencies>
--- P0-02 ---
**P0-02 Core utilities: Log, Json, Config.** Depends: P0-01
Deliverable: `core/Log.ahk`, `core/Json.ahk` (wraps the chosen vendored library, choice recorded in `THIRD_PARTY.md`), `core/Config.ahk` per 4.6/4.7 with defaults, merge, JSONC comment/trailing-comma tolerance for `.devdeck.json`.
Acceptance: invalid JSON never crashes; merge precedence is defaults < global < project; log rotation works.
Verify: unit tests (written in P0-03; until then include temporary asserts replaced by P0-03).

--- P0-06 ---
**P0-06 Fuzzy matcher.** Depends: P0-03
Deliverable: `core/Fuzzy.ahk`: `Fuzzy.Score(query, text) -> number|-1`, `Fuzzy.Filter(query, items, getText) -> sorted items`. Subsequence match with bonuses for word-start, camelCase boundary, consecutive characters, path separators; case-smart. Optional per-item multi-field weighting (title > subtitle).
Acceptance: deterministic ranking tests (for example `"npd"` ranks `npm run dev` above `npm prune --dry`); 5k items filtered in < 50 ms.
Verify: tests plus benchmark test with a generated dataset.

The text above is the PLAN for earlier slices, not the code. Before coding, read the actual files those slices produced and conform to their real signatures. If the real code differs from the plan, follow the real code and report the difference.
</dependencies>

<slice_spec>
**P0-07 Overlay shell (UI).** Depends: P0-02, P0-06
Deliverable: `core/Overlay.ahk` per 4.4: borderless always-on-top GUI with Edit + ListView (owner-drawn is optional; plain ListView acceptable at first), fuzzy filtering with debounce, keyboard navigation, footer hint line, optional preview pane, `Ctrl+K` action menu, focus restore on close, monitor-aware centering, DPI-correct sizing, dark/light mode best-effort.
Acceptance: Overlay demo with 5k synthetic items is smooth; Esc restores prior focus; multi-monitor and mixed-DPI placement correct.
Verify: demo script `tests\manual\overlay_demo.ahk` plus manual checklist.
</slice_spec>

<interfaces>
### 4.4 Overlay and items

```
class Item {
    id          ; unique string within provider result
    title       ; main text (searched)
    subtitle    ; secondary text (searched, dimmer)
    detail      ; optional long text for preview pane
    tag         ; short badge text, e.g. "npm", "LISTEN", "json"
    data        ; arbitrary payload for actions
    actions     ; Array of {key, label, run(item, ctx)}; first action is the default (Enter)
}
Overlay.Show(provider, ctx, opts?)   ; provider: Func(query, ctx) -> Array of Item; opts: {placeholder, preview: bool, multiSelect: bool, onClose}
Overlay.Hide()
```
Behavior: opens within 150 ms of hotkey on a warm process; fuzzy filtering on every keystroke for lists under 5k items without UI stutter; Up/Down/PgUp/PgDn/Home/End navigation; Enter = default action; `Ctrl+K` opens action menu for the selected item; `Esc` closes and restores focus to the previously focused window; per-action hotkeys displayed in a footer hint line; position centered on the monitor containing the foreground window.

### 4.6 Config

```
Config.Global() -> Map                      ; merged defaults + %APPDATA%\DevDeck\config.json
Config.ForProject(projectRoot) -> Map       ; global merged with <root>\.devdeck.json
Config.Module(name, projectRoot := "") -> Map
```
Unknown keys are preserved; invalid JSON yields a logged error and defaults, never a crash.

### 4.7 Logging

```
Log.Debug/Info/Warn/Error(msg, extra?)      ; to %LOCALAPPDATA%\DevDeck\devdeck.log, rotated at ~1 MB, 3 files kept
```
</interfaces>

<implementation_notes>
- AHK's ListView is not virtual: cap rendered rows (configurable, default ~200) and show a "+N more" hint. Refill with LV.Opt("-Redraw") ... LV.Opt("+Redraw"); debounce filter input (~30 ms, one-shot SetTimer).
- Up/Down/PgUp/PgDn/Enter/Esc/Ctrl+K typed in the Edit control must not move its caret: intercept with `#HotIf WinActive("ahk_id " gui.Hwnd)` hotkeys or OnMessage(WM_KEYDOWN).
- Focus restore: store the previously foreground hwnd before showing; on close, WinActivate it (verify it still exists).
- Monitor choice: the monitor of the previously foreground WINDOW (MonitorFromWindow), not the mouse. Scale sizes by that monitor's DPI.
- Dark mode, best effort and never blocking: DwmSetWindowAttribute(hwnd, 20, &1, 4) and SetWindowTheme(hwnd, "DarkMode_Explorer", 0), driven by the AppsUseLightTheme registry value.
- Ship tests/manual/overlay_demo.ahk with 5,000 synthetic items that prints measured filter times.
</implementation_notes>

<known_risks>
- Mixed-DPI coordinate errors -> Per-monitor DPI awareness v2, explicit DPI math, manual matrix
</known_risks>

<ahk_v2_rules>
Coding agents regularly emit AHK v1 syntax. Every slice prompt must state:

- This is **AutoHotkey v2**. Use expression syntax everywhere. Assignment is `:=`; there is no legacy `%var%` syntax and no command-style calls (`MsgBox "text"` is fine as a function call, `MsgBox, text` is v1 and wrong).
- Use **`Map()`** for dictionaries (not object literals as maps); `Array()`/`[]` for lists. Object literals `{a: 1}` are plain objects. Index maps with `m["key"]`.
- Functions use `Name(params) { ... }`; fat-arrow `(x) => expr` for lambdas; closures capture by reference.
- Classes: `class Foo { __New(...) {...} static Bar() {...} }`. Prefer classes with `static` methods for module singletons.
- GUI: `g := Gui("+AlwaysOnTop -Caption +ToolWindow")`, `g.Add("Edit", ...)`, events via `ctrl.OnEvent("Change", Handler)`. Do not use v1 `Gui, Add`.
- DLL/struct work: `Buffer(size, 0)`, `NumPut("ptr", value, buf, offset)` / `NumGet(buf, offset, "ptr")` (note v2 argument order), `StrGet`/`StrPut` with `"UTF-16"` for wide strings, `A_PtrSize` for pointer-size-dependent offsets. Always check `DllCall` return values and `A_LastError` where relevant.
- Hotkeys: use `#HotIf` contexts for conditional hotkeys; register dynamic hotkeys with `Hotkey(keyName, callback, "On")`.
- Error handling: `try ... catch as e` with `e.Message`, `e.What`, `e.Extra`. Never swallow errors silently; log them.
- Paths: build with `A_ScriptDir`, `A_AppData`, `EnvGet("LOCALAPPDATA")`; includes via `#Include "%A_ScriptDir%\..."` forms must follow v2 rules (use `#Include "relative\path.ahk"` or `#Include <Lib>`).
- Timers: `SetTimer(callback, period)`; one-shot with negative period. UI must never block: long work goes through Exec with timeouts or timer-sliced loops.
- Clipboard: `A_Clipboard`, `ClipWait(timeout)`, save/restore via `ClipboardAll()`; always restore the user's clipboard unless the action is explicitly "replace clipboard".
- Stdout in tests/CLI mode: `FileAppend(text, "*")`.
- Per-monitor DPI awareness must be set at startup (`DllCall("SetThreadDpiAwarenessContext", "ptr", -4)`); all window/monitor math must be DPI-correct. Verify rather than assume.
</ahk_v2_rules>

<cross_cutting_requirements>
- **Performance:** cold start < 500 ms; hotkey-to-visible < 150 ms warm; filtering 5k items < 50 ms per keystroke; idle CPU ~0% (no polling timers faster than 1 s when idle except explicitly active LogTail/GitPulse views).
- **Never block the UI thread** for more than ~100 ms. Slow work (git, docker, netstat-like scans) either runs through `Exec` with timeouts or is cached.
- **Failure behavior:** every module degrades gracefully (shows an item such as "cwd unknown, press X" instead of crashing). Every unexpected error is logged.
- **Safety:** destructive actions (kill process tree, git reset/force operations, clipboard replace on large content, file overwrite) require explicit confirmation unless config says otherwise. Killing critical system processes is refused unless the user confirms twice.
- **Privacy:** no network calls except where a module's purpose requires it (DocPeek, Apilet). No telemetry, ever. State this in the README.
- **Accessibility/UX:** everything reachable by keyboard; respects Windows dark/light mode (best-effort); text scaling via DPI.
- **Docs:** every slice that adds user-facing behavior updates the README feature list or the relevant `docs/` page.
- **Commits:** each slice ends with a conventional-commit message and an updated `CHANGELOG.md` entry.
</cross_cutting_requirements>

<out_of_scope>
Do not implement any other slice, and do not add features beyond <slice_spec>. Deferred/non-goals for the whole project:
- **Apilet** (HTTP client overlay): post-1.0 candidate. If later added: engine via `curl.exe` for streaming/timing, `.http` (REST Client syntax) parsing.
- Terminal output capture (screen scraping or injecting into terminal processes) for LogTail: file tailing only.
- Docker container -> compose service port mapping inside Ports: post-1.0.
- Tiling window manager interop (Komorebi/GlazeWM/FancyZones): post-1.0.
- A full YAML or TOML implementation: only the restricted readers defined above.
- Any telemetry, accounts, cloud sync, or auto-update that is not explicitly opt-in.
- Linux/macOS support.
</out_of_scope>

<definition_of_done>
A slice is done only when:
1. All acceptance criteria are met, or deviations are reported explicitly.
2. Tests added/updated and `tests\run.ahk` passes; the report lists which tests are automated and which checks were manual.
3. No AHK v1 syntax; script loads without warnings under AHK v2.
4. Errors are logged, nothing crashes on bad input.
5. Docs/CHANGELOG updated if user-facing.
6. The agent's final report states: what was built, what was verified (and how), what could not be verified, any deviation, and suggested follow-ups.
</definition_of_done>

## Instructions

Work through these steps in order:

1. **Inspect the repo.** List the files created by the dependency slices, read the real signatures of everything you will call, and note any difference from <interfaces> / <dependencies>.
2. **Implement** the deliverable exactly as written in <slice_spec>, creating or modifying only the files it names plus tests and docs. Use AutoHotkey v2 syntax only (<ahk_v2_rules>).
3. **Test.** Write tests with `tests/harness.ahk` for all pure logic (if the harness does not exist yet because an earlier slice has not been built, write a small temporary self-check script and say so). For anything that needs a real window, terminal, monitor or network, write a manual checklist in `tests/manual/P0-07.md` with exact steps and expected results.
4. **Run** `AutoHotkey64.exe tests\run.ahk` and any demo script you created; fix failures. If you cannot run something (no Windows Terminal, single monitor, no git, no network), say so explicitly instead of claiming it works.
5. **Document and commit.** Update README/docs and CHANGELOG for user-facing behavior; use a conventional-commit message (`feat(<area>): ...`) that mentions slice P0-07.
6. **Report** using exactly these headings: `Built`, `Verified (automated)`, `Verified (manual)`, `Not verified`, `Deviations from the spec`, `Suggested follow-ups`. Never claim something was verified unless you ran it.
