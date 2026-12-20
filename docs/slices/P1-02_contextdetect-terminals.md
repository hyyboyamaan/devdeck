# SLICE P1-02: ContextDetect: terminals

**Goal:** Implement slice P1-02 ("ContextDetect: terminals", PHASE 1 — Context engine + Ports (release v0.1)) of the DevDeck AutoHotkey v2 project so that every acceptance criterion in <slice_spec> is met and verified, touching nothing outside this slice's scope.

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
--- P0-05 ---
**P0-05 ProcInfo (native process inspection).** Depends: P0-04
Deliverable: `core/ProcInfo.ahk` per 4.2: Toolhelp32 snapshot for ppid/exe, `QueryFullProcessImageNameW` for path, `NtQueryInformationProcess` + `ReadProcessMemory` to read `CommandLine` and `CurrentDirectory` from the target PEB.
Details the agent must handle: 64-bit target (PEB at `ProcessBasicInformation.PebBaseAddress`, `ProcessParameters` at PEB+0x20, `CurrentDirectory.DosPath` at offset 0x38, `CommandLine` at 0x70 in `RTL_USER_PROCESS_PARAMETERS`); 32-bit (WOW64) target (use `ProcessWow64Information` to get the 32-bit PEB, `ProcessParameters` at PEB32+0x10, `CurrentDirectory` at 0x24, `CommandLine` at 0x40; 32-bit pointers and `UNICODE_STRING32`). These offsets must be **verified by tests against live processes** (spawn a 64-bit and a 32-bit child in a known directory and assert) rather than trusted blindly. Access-denied returns `accessDenied: true` with empty fields. Handle process exit races. Strip the trailing backslash from non-root cwd.
Acceptance: correct cwd/cmdline for own children (64- and 32-bit if a 32-bit exe is available, else documented as untested); graceful for protected processes; `Parents()` stops on cycles.
Verify: tests plus manual run against a SYSTEM process.

--- P1-01 ---
**P1-01 Shell integration hooks (cwd publishing).** Depends: P0-02
Deliverable: `shell-integration/pwsh.ps1` (wraps the `prompt` function, preserving the user's existing prompt, writes the current location to `%LOCALAPPDATA%\DevDeck\cwd\<PID>.txt` atomically and emits OSC 9;9 for Windows Terminal), `bash.sh` (for Git Bash/WSL-interop via `PROMPT_COMMAND`, writing Windows-style paths), `cmd-notes.md` (cmd's real process cwd is already readable via PEB; document an optional `PROMPT` that emits OSC 9;9). Include `core/Shell.ahk`: `Shell.ReadHookCwd(pid)` with staleness handling (PID reuse check via process start time, file removal on shell exit best-effort, ignore files whose process is gone).
Key rationale to include in the slice: PowerShell's `Set-Location` does **not** change the process's real working directory, so PEB-based detection alone is wrong for PowerShell; the hook is the accurate source and PEB is the fallback.
Acceptance: after `cd` in a hooked pwsh session, `Shell.ReadHookCwd(pid)` returns the new directory within one prompt; stale files are ignored.
Verify: tests for parsing/staleness plus manual in pwsh and Git Bash.

The text above is the PLAN for earlier slices, not the code. Before coding, read the actual files those slices produced and conform to their real signatures. If the real code differs from the plan, follow the real code and report the difference.
</dependencies>

<slice_spec>
**P1-02 ContextDetect: terminals.** Depends: P0-05, P1-01
Deliverable: `core/ContextDetect.ahk` `Capture()` for: cmd, standalone PowerShell, Windows Terminal (resolve candidate shells from the process tree under `WindowsTerminal.exe`/`OpenConsole.exe`; choose the active tab's shell via UIA selected-tab inspection when possible; if ambiguous, prefer hook files with the most recent timestamp among candidates; record `cwdSource`), conhost windows. Priority for cwd: shell-hook > PEB > UIA title parsing > none. Project root walk-up with configurable markers. Includes `core/Uia.ahk` wrapper isolating the UIA library.
Acceptance: `Context.cwd` correct for cmd, pwsh (hooked and unhooked fallback documented), and Windows Terminal with multiple tabs (hooked). Ambiguity is reported, never silently wrong.
Verify: tests for pure parts (marker walk-up, title parsing); manual matrix checklist (shell x terminal).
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

### 4.2 Process inspector

```
class ProcInfo {
    static Get(pid) -> {pid, ppid, exe, exePath, cmdline, cwd, startTime, accessDenied: bool, bitness: 32|64}  ; never throws; fields "" if unavailable
    static Parents(pid) -> Array of the same shape (nearest parent first, stop at root or cycle)
    static Children(pid) -> Array
    static ListAll() -> Array of {pid, ppid, exe}         ; via Toolhelp32 snapshot
    static Kill(pid, tree := false) -> bool
}
```

### 4.7 Logging

```
Log.Debug/Info/Warn/Error(msg, extra?)      ; to %LOCALAPPDATA%\DevDeck\devdeck.log, rotated at ~1 MB, 3 files kept
```
</interfaces>

<implementation_notes>
- Windows Terminal hosts every tab in one window process; the shells are descendants of WindowsTerminal.exe (typically via OpenConsole.exe). Candidate list = shell processes (cmd, powershell, pwsh, bash, wsl, nu, ...) that are direct children of those console hosts. Ignore grandchildren (node, python, ...): those are programs running inside the shell.
- UIA selected-tab information is only a hint (tab-to-shell mapping by title is unreliable). Resolution order: one candidate -> use it; several -> prefer the candidate whose hook file was written most recently; otherwise report ambiguity (cwd = "", cwdSource = "none", plus a list of candidates) so the UI can offer a picker. Never silently guess.
- cwd priority: shell-hook > PEB > title parse (only for titles that are clearly paths) > none; set cwdSource accordingly.
- Keep UIA behind core/Uia.ahk with a time budget (UIA calls can hang on busy apps): Capture() must spend at most ~150 ms in UIA, then skip and log.
- Capture() must never throw.
</implementation_notes>

<known_risks>
- PowerShell cwd not reflected in process cwd -> Shell hook first, PEB fallback, report `cwdSource`
- Windows Terminal active-tab shell ambiguity -> UIA selected tab + hook timestamps; report ambiguity instead of guessing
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
3. **Test.** Write tests with `tests/harness.ahk` for all pure logic (if the harness does not exist yet because an earlier slice has not been built, write a small temporary self-check script and say so). For anything that needs a real window, terminal, monitor or network, write a manual checklist in `tests/manual/P1-02.md` with exact steps and expected results.
4. **Run** `AutoHotkey64.exe tests\run.ahk` and any demo script you created; fix failures. If you cannot run something (no Windows Terminal, single monitor, no git, no network), say so explicitly instead of claiming it works.
5. **Document and commit.** Update README/docs and CHANGELOG for user-facing behavior; use a conventional-commit message (`feat(<area>): ...`) that mentions slice P1-02.
6. **Report** using exactly these headings: `Built`, `Verified (automated)`, `Verified (manual)`, `Not verified`, `Deviations from the spec`, `Suggested follow-ups`. Never claim something was verified unless you ran it.
