# SLICE P2-06: CommandDeck module

**Goal:** Implement slice P2-06 ("CommandDeck module", PHASE 2 — CommandDeck (release v0.2)) of the DevDeck AutoHotkey v2 project so that every acceptance criterion in <slice_spec> is met and verified, touching nothing outside this slice's scope.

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
--- P2-01 ---
**P2-01 Parser framework + package.json.** Depends: P0-03
Deliverable: `modules/commanddeck/parsers/*.ahk` common interface `Parser.Detect(root) -> bool`, `Parser.Parse(root) -> Array of Command {source, name, command, cwd, description}`. First parser: `package.json` scripts, with package-manager detection (lockfile: `pnpm-lock.yaml` -> pnpm, `yarn.lock` -> yarn, `bun.lockb`/`bun.lock` -> bun, else npm), workspaces (monorepo packages listed as separate sources), and `scripts` ordering preserved.
Acceptance: fixtures for each manager and a monorepo produce expected commands (for example `pnpm run dev`).
Verify: tests with fixtures.

--- P2-02 ---
**P2-02 Parsers: Makefile and justfile.** Depends: P2-01
Deliverable: Makefile targets (ignore pattern rules and `.PHONY`-like special targets, pick up `##` doc comments), justfile recipes (including doc comments, parameters shown in the description).
Acceptance: fixture-based tests; edge cases (variables, includes ignored gracefully).

--- P2-03 ---
**P2-03 Parsers: docker-compose and Procfile.** Depends: P2-01
Deliverable: a **restricted YAML reader** sufficient for compose files (the `services:` mapping keys, `profiles`, `build`, `image`, `ports`, `command` as strings) written as an indentation-based parser limited to that subset (document the limits; do not claim full YAML). Generates commands: `docker compose up <svc>`, `up -d`, `logs -f`, `down`, `build`, `exec <svc> sh` (selectable per service). `Procfile` entries -> commands.
Acceptance: fixtures including anchors/aliases degrade gracefully (service still listed even if details unparseable).

--- P2-04 ---
**P2-04 Parsers: pyproject, tasks.json, poetry/hatch/PDM scripts.** Depends: P2-01
Deliverable: a **restricted TOML reader** for `pyproject.toml` (`[project.scripts]`, `[tool.poetry.scripts]`, `[tool.hatch.envs.*.scripts]`, `[tool.pdm.scripts]`, `[tool.pytest.ini_options]` presence adds `pytest` entries), `.vscode/tasks.json` (JSONC; labels, commands, args, `cwd` with `${workspaceFolder}` substitution), optional `tox.ini` env names. Detect tool runners (uv/poetry/pdm/hatch) from lockfiles.
Acceptance: fixtures per format, variable substitution tested.

--- P2-05 ---
**P2-05 Runner: spawn into the right shell.** Depends: P1-02, P0-04
Deliverable: `modules/commanddeck/Runner.ahk` with modes: (a) **spawn** (default): new Windows Terminal tab in the project root (`wt.exe -w 0 new-tab -d <root> <shell> -NoExit -Command <cmd>`; fall back to `cmd /k`/`pwsh -NoExit` when `wt` is absent), preferred shell configurable (pwsh/powershell/cmd/bash); (b) **inject**: paste the command into the focused terminal (clipboard paste + Enter, clipboard restored), only when the focused window's detected shell cwd equals the project root unless forced; (c) **background**: run hidden via Exec and surface exit status as a notification. Proper quoting/escaping per shell, tested.
Acceptance: quoting tests for commands with quotes, `&&`, `%`, `$`, spaces in paths across pwsh/cmd/bash.
Verify: unit tests for quoting builders plus manual matrix.

--- P0-08 ---
**P0-08 Registry and tray.** Depends: P0-02, P0-07
Deliverable: `core/Registry.ahk` per 4.5; hotkey binding from config (override/disable); tray menu lists modules, "Open config", "Open log folder", "Reload", "Exit"; conflict detection when a hotkey fails to register (logged and shown once).
Acceptance: a dummy "hello" module registers, shows an overlay with items, runs an action.
Verify: tests for config-driven binding logic (pure parts) plus manual.

The text above is the PLAN for earlier slices, not the code. Before coding, read the actual files those slices produced and conform to their real signatures. If the real code differs from the plan, follow the real code and report the difference.
</dependencies>

<slice_spec>
**P2-06 CommandDeck module.** Depends: P2-01..P2-05, P0-08
Deliverable: module wiring: detect project from `Context`, aggregate commands from all parsers (monorepo-aware), rank by frecency (history file in state dir) then fuzzy, actions: run (default per config mode), run in new tab, run in background, copy command, edit-before-run (inline edit field), pin/favorite. Handles "no project found" with a directory picker and recent projects list. Per-repo `.devdeck.json` can add custom commands.
Acceptance: demo line "One hotkey runs any project command, from any shell" works from Windows Terminal, VS Code, and cmd.
Verify: manual matrix; unit tests for ranking/frecency.
</slice_spec>

<interfaces>
### 4.1 Context

```
class Context {
    hwnd        ; foreground window handle
    pid         ; owning process of the window
    exe         ; e.g. "WindowsTerminal.exe", "Code.exe"
    title       ; window title
    kind        ; "terminal" | "editor" | "browser" | "explorer" | "other"
    shellPid    ; PID of the active shell process if resolvable, else 0
    cwd         ; best-known working directory ("" if unknown)
    cwdSource   ; "shell-hook" | "peb" | "uia" | "title" | "editor-workspace" | "none"
    projectRoot ; nearest ancestor of cwd containing a marker (.git, package.json, pyproject.toml, Makefile, justfile, docker-compose*.yml, .devdeck.json); "" if none
    editor      ; "vscode" | "jetbrains" | "vim" | "other" | ""
    filePath    ; best-known open file path, "" if unknown
    language    ; language id (vscode language ids) or ""
}
ContextDetect.Capture() -> Context          ; never throws; fills what it can
```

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

### 4.5 Module registry

```
class Module {
    name        ; "ports"
    title       ; "Ports"
    defaultHotkey ; e.g. "^!p"
    Init(cfg)   ; called once at startup with the module's config subtree
    Invoke(ctx) ; called on hotkey; typically calls Overlay.Show(...)
}
Registry.Register(moduleInstance)
Registry.StartAll()     ; reads config, binds hotkeys (config can override defaultHotkey or disable a module), builds tray menu entries
```

### 4.6 Config

```
Config.Global() -> Map                      ; merged defaults + %APPDATA%\DevDeck\config.json
Config.ForProject(projectRoot) -> Map       ; global merged with <root>\.devdeck.json
Config.Module(name, projectRoot := "") -> Map
```
Unknown keys are preserved; invalid JSON yields a logged error and defaults, never a crash.
</interfaces>

<known_risks>
- PowerShell cwd not reflected in process cwd -> Shell hook first, PEB fallback, report `cwdSource`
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
3. **Test.** Write tests with `tests/harness.ahk` for all pure logic (if the harness does not exist yet because an earlier slice has not been built, write a small temporary self-check script and say so). For anything that needs a real window, terminal, monitor or network, write a manual checklist in `tests/manual/P2-06.md` with exact steps and expected results.
4. **Run** `AutoHotkey64.exe tests\run.ahk` and any demo script you created; fix failures. If you cannot run something (no Windows Terminal, single monitor, no git, no network), say so explicitly instead of claiming it works.
5. **Document and commit.** Update README/docs and CHANGELOG for user-facing behavior; use a conventional-commit message (`feat(<area>): ...`) that mentions slice P2-06.
6. **Report** using exactly these headings: `Built`, `Verified (automated)`, `Verified (manual)`, `Not verified`, `Deviations from the spec`, `Suggested follow-ups`. Never claim something was verified unless you ran it.
