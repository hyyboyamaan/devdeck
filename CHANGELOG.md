# Changelog

## [Unreleased]

## [1.0.0] - 2026-12-21

### Added
- P7-06: v1.0.0 release — set `DEVDECK_VERSION := "1.0.0"` in `devdeck.ahk`,
  consolidated changelog, added `docs/release-1.0.md` release notes & launch
  checklist, and verified all 54 slices.
- P7-01: Settings UI — `core/SettingsUI.ahk` (module enable/disable, hotkey
  rebinding, shell & theme preferences, atomic `SaveGlobalConfig` preserving
  unknown keys). Tests in `tests/P7-01_settings_ui_test.ahk`.
- P7-02: Installer-less distribution & autostart — `core/Dist.ahk` and
  `scripts/build-release.ps1` (portable mode, `HKCU\...\Run` autostart toggle,
  opt-in-only GitHub release check). Tests in `tests/P7-02_dist_test.ahk`.
- P7-03: Resilience pass — `core/Resilience.ahk` (global `OnError` stack-trace
  logging, hotkey re-entrancy guards in `Registry.InvokeModule`, module init
  isolation, `tests/manual/P7-03.md`). Tests in `tests/P7-03_resilience_test.ahk`.
- P7-04: Compatibility matrix & docs — `docs/compatibility.md`, `SECURITY.md`,
  and updated `README.md` documentation links.
- P7-05: CI & line endings — `.github/workflows/ci.yml` (runs AutoHotkey v2
  `tests\run.ahk` on `windows-latest` and attaches `DevDeck-portable.zip` on
  `v*` tags) and `.gitattributes`.

## [0.6.0] - 2026-12-21

### Added
- P6-03: DocPeek module & v0.6 release prep — `modules/docpeek/DocPeek.ahk`
  (selection-to-query capture, open/preview/copy URL/copy code block/insert
  snippet actions, per-language source memory), wired `DocPeekModule` into
  `devdeck.ahk`, updated `README.md`. Tests in `tests/P6-03_docpeek_test.ahk`.
- P6-01: DocPeek sources & offline cache — `modules/docpeek/DocSources.ahk`
  (project markdown heading indexer, DevDocs offline `index.json`/`db.json`
  cache, MDN & `tldr` providers, language-aware ranking). Tests in
  `tests/P6-01_doc_sources_test.ahk`.
- P6-02: DocPeek WebView2 overlay & fallback — `modules/docpeek/WebViewHost.ahk`
  (runtime/loader check, HTML sanitization, theme-aware CSS, external link policy,
  plain-text fallback). Tests in `tests/P6-02_webview2_test.ahk`.

## [0.5.0] - 2026-12-21

### Added
- P5-07: v0.5 release prep — wired `SnippetForgeModule` and `LogTailModule` into `devdeck.ahk`, updated `README.md` with SnippetForge and LogTail docs and GIF placeholders.
- P5-01: SnippetForge VS Code snippet parser — `modules/snippetforge/SnippetParser.ahk`
  (JSONC `.code-snippets`/language file parsing, `$1`/`${1:default}`/`${1|a,b|}`/
  `$0`/mirrors/variables with `${VAR:default}`). Tests in
  `tests/P5-01_snippet_parser_test.ahk`.
- P5-02: Snippet sources & language scope — `modules/snippetforge/SnippetSources.ahk`
  (loads VS Code user, `.vscode/*.code-snippets`, and DevDeck snippet dirs,
  filters by `Context.language`, indexes by prefix). Tests in
  `tests/P5-02_snippet_sources_test.ahk`.
- P5-03: SnippetForge expansion engine — `modules/snippetforge/Expander.ahk`
  (clipboard-restoring paste expansion, `Tab`/`Shift+Tab`/`Esc` session
  navigation, per-app newline/indent profiles, `docs/snippetforge.md`). Tests in
  `tests/P5-03_expander_test.ahk`.
- P5-04: SnippetForge overlay & authoring — `modules/snippetforge/SnippetForge.ahk`
  (searchable snippet picker, create-snippet-from-clipboard/selection, delete,
  VS Code import, prefix collision detection). Tests in
  `tests/P5-04_snippetforge_test.ahk`.
- P5-05: LogTail engine — `modules/logtail/Tailer.ahk` (`CreateFileW` shared
  read/write/delete, `GetFileInformationByHandle` rotation & truncation detection,
  UTF-8/UTF-16LE/BE BOM & heuristic decoding, partial-line idle flush, bounded
  ring buffer). Tests in `tests/P5-05_logtail_engine_test.ahk`.
- P5-06: LogTail UI & filtering — `modules/logtail/LogTail.ahk` (multi-source
  timestamp merge, substring/regex/case/invert filter with inline regex error,
  level detection, timestamp jump, copy matching, 50k lines benchmarked at 78 ms).
  Tests in `tests/P5-06_logtail_ui_test.ahk`.

## [0.4.0] - 2026-12-21

### Added
- P4-08: v0.4 release prep — wired `GitPulseModule`, `CrossRepoModule`, and `WorkspaceModule` into `devdeck.ahk`, updated `README.md` with GitPulse and Workspace docs and GIF placeholders.
- P4-01: GitPulse Git service layer — `modules/gitpulse/Git.ahk` (`RepoRoot`,
  `Status` via `porcelain=v2`, `Branches`, `Stashes`, `LogSummary`, `Diff`,
  `BuildPrUrl` for GitHub/GitLab/Bitbucket/Azure DevOps, TTL cache). Tests in
  `tests/P4-01_git_test.ahk`.
- P4-02: GitPulse Ambient Widget — `modules/gitpulse/AmbientWidget.ahk`
  (`SetWinEventHook` foreground tracking, click-through badge with repo/branch/dirty/ahead-behind,
  configurable corner placement). Tests in `tests/P4-02_ambient_widget_test.ahk`.
- P4-03: GitPulse quick panel actions — `modules/gitpulse/GitPulse.ahk` (branch
  switch/create, commit with templates, push/pull/fetch, stash push/pop, diff
  preview, PR/remote links, and typed-CONFIRM guard for destructive ops). Tests
  in `tests/P4-03_gitpulse_actions_test.ahk`.
- P4-04: Cross-repo status — `modules/gitpulse/CrossRepo.ahk` (repo root &
  scan_dirs discovery, needs-attention sorting, concurrency-limited & cancellable
  status scans, fetch all, open in terminal/editor). Tests in
  `tests/P4-04_cross_repo_test.ahk`.
- P4-05: Workspace model & config — `modules/workspace/WorkspaceConfig.ahk`
  (schema validation for `run`/`terminal`/`editor`/`browser`/`url`/`docker`
  steps, percentage & named zone-to-rect geometry, monitor selection with primary
  fallback). Tests in `tests/P4-05_workspace_config_test.ahk`.
- P4-06: Workspace launcher & placement engine — `modules/workspace/Launcher.ahk`
  (`wt.exe` tab/split-pane & browser command builders, pre-launch window snapshot
  matching, stability + 500 ms re-apply placement, fault-isolated step execution).
  Tests in `tests/P4-06_workspace_launcher_test.ahk`.
- P4-07: Workspace session capture & persistence — `modules/workspace/Workspace.ahk`
  (capture visible windows into `.devdeck.json`, recent workspaces history,
  graceful close of launched windows, `WorkspaceModule`). Tests in
  `tests/P4-07_workspace_session_test.ahk`.

## [0.3.0] - 2026-12-21

### Added
- P3-08: v0.3 release prep — wired `ClipForgeModule` into `devdeck.ahk`, updated `README.md` with ClipForge docs and GIF placeholder.
- P3-01: ClipForge TransformRegistry & plugin format —
  `modules/clipforge/Registry.ahk`, `docs/writing-a-transform.md`, safe
  `SafeAccepts`/`SafeRun` wrappers, and user-transform loader. Tests in
  `tests/P3-01_transform_registry_test.ahk`.
- P3-02: ClipForge Detection layer — `modules/clipforge/Detector.ahk` and
  `docs/clipforge-detection.md` classifying 19+ formats (`json`, `jsonl`,
  `jwt`, `base64`, `csv`, `tsv`, `sql`, `xml`, `html`, `stack-trace`, etc.).
  Tests in `tests/P3-02_detector_test.ahk`.
- P3-03: Encoding & text transforms — `modules/clipforge/transforms/{Encoding,TextOps}.ahk`
  (Base64/Base64URL, URL, HTML, JSON/regex escape, BCrypt MD5/SHA1/SHA256/SHA512,
  case conversions, line ops, and regex extractors). Tests in
  `tests/P3-03_transforms_enc_text_test.ahk`.
- P3-04: Data format transforms — `modules/clipforge/transforms/DataFormats.ahk`
  (JSON prettify/minify/sort, JSON <-> restricted YAML, RFC 4180 CSV <-> JSON,
  Markdown table -> CSV, JSONPath, JSONL <-> JSON). Tests in
  `tests/P3-04_transforms_data_test.ahk`.
- P3-05: CodeGen, JWT & Time transforms — `modules/clipforge/transforms/TypesJwtTime.ahk`
  (JSON -> TypeScript/Python/Go/Rust types with array shape merging & nullability,
  offline JWT decode, and Unix/ISO timestamp converter). Tests in
  `tests/P3-05_transforms_types_jwt_time_test.ahk`.
- P3-06: ClipForge Utility Belt — `modules/clipforge/UtilityBelt.ahk` (live PCRE
  regex tester, LCS unified line diff, 5-field cron explainer & next-N-runs).
  Tests in `tests/P3-06_utility_belt_test.ahk`.
- P3-07: ClipForge module + paste-through — `modules/clipforge/ClipForge.ahk`
  (clipboard classification, confidence/recency ranking, live preview,
  paste-through with clipboard restore, transform chaining with breadcrumbs,
  5 MB size guard). Tests in `tests/P3-07_clipforge_test.ahk`.

## [0.2.0] - 2026-12-21

### Added
- P2-07: v0.2 release prep — wired `CommandDeckModule` into `devdeck.ahk`, updated `README.md` with CommandDeck docs and GIF placeholder.
- P2-01: CommandDeck parser framework + `package.json` parser —
  `modules/commanddeck/parsers/{Parser,PackageJson}.ahk` with lockfile-based
  package-manager detection (`pnpm`, `yarn`, `bun`, `npm`), script order
  preservation, and monorepo workspace expansion. Tests in
  `tests/P2-01_parser_package_json_test.ahk`.
- P2-02: `Makefile` and `justfile` parsers —
  `modules/commanddeck/parsers/{Makefile,Justfile}.ahk` supporting `##` doc
  comments, recipe parameters, and ignoring `.PHONY`/pattern/variable lines.
  Tests in `tests/P2-02_parsers_make_just_test.ahk`.
- P2-03: `docker-compose` (restricted YAML subset) and `Procfile` parsers —
  `modules/commanddeck/parsers/{DockerCompose,Procfile}.ahk`. Tests in
  `tests/P2-03_parsers_compose_procfile_test.ahk`.
- P2-04: `pyproject.toml`, `tox.ini`, and `.vscode/tasks.json` parsers —
  `modules/commanddeck/parsers/{Pyproject,VsCodeTasks}.ahk` with uv/poetry/pdm/hatch
  runner detection and `${workspaceFolder}` substitution. Tests in
  `tests/P2-04_parsers_py_tasks_test.ahk`.
- P2-05: CommandDeck Runner — `modules/commanddeck/Runner.ahk` (`spawn`,
  `inject` with cwd guard & clipboard restore, and `background` modes across
  `pwsh`, `powershell`, `cmd`, and `bash`). Tests in `tests/P2-05_runner_test.ahk`.
- P2-06: CommandDeck module — `modules/commanddeck/CommandDeck.ahk` (aggregates
  all 7 parsers + `.devdeck.json`, pin/frecency ranking, project picker fallback).
  Tests in `tests/P2-06_commanddeck_test.ahk`.

## [0.1.0] - 2026-12-21

### Added
- P1-06: v0.1 release prep — wired `devdeck.ahk` with `PortsModule`, added
  `README.md`, `docs/architecture.md`, `docs/cwd-detection.md`,
  `scripts/build.ps1`, and `.github/ISSUE_TEMPLATE/*`.
- P0-01: Repo bootstrap.
- P0-02: Core utilities — `core/Log.ahk` (rotating file log), `core/Json.ahk`
  (facade over vendored `lib/JSON.ahk`), `core/Config.ahk` (defaults < global
  < project merge, JSONC-tolerant, never crashes on bad input). Test suite in
  `tests/P0-02_test.ahk`.
- P0-03: Test harness — `tests/harness.ahk` and `tests/run.ahk` with `--filter`
  and unwired-file discovery.
- P0-04: Process runner — `core/Exec.ahk` (`Exec.Capture` and `Exec.Spawn`
  via `CreateProcessW`, `CREATE_NO_WINDOW`, timeout/kill, UTF-8/custom
  encoding, `cwd`/`env`/`stdin` options). Tests in `tests/P0-04_exec_test.ahk`.
- P0-05: Native process inspection — `core/ProcInfo.ahk` (`Get`, `Parents`,
  `Children`, `ListAll`, `Kill` with 64-bit and 32-bit WOW64 PEB inspection
  and graceful access-denied handling). Tests in `tests/P0-05_procinfo_test.ahk`.
- P0-06: Fuzzy matcher — `core/Fuzzy.ahk` (`Fuzzy.Score` and `Fuzzy.Filter`
  with word-start, camelCase, path-separator, consecutive, smart-case, and
  optional `title > subtitle` multi-field weighting; < 50 ms on 5k items).
  Tests in `tests/P0-06_fuzzy_test.ahk`.
- P0-07: Overlay shell UI — `core/Overlay.ahk` (`Item` and `Overlay.Show/Hide`
  with borderless always-on-top GUI, debounced fuzzy filtering, 200-row cap,
  keyboard navigation, `Ctrl+K` action menu, preview pane, focus restore,
  monitor/DPI-aware centering, and best-effort dark/light mode). Tests in
  `tests/P0-07_overlay_test.ahk` and demo in `tests/manual/overlay_demo.ahk`.
- P0-08: Module registry and tray — `core/Registry.ahk` (`Module` base class,
  `Registry.Register/StartAll`, config-driven hotkey binding with override and
  disable, conflict detection logged and notified once, tray menu with
  modules, Open config, Open log folder, Reload, Exit). Tests in
  `tests/P0-08_registry_test.ahk` and demo in `tests/manual/registry_hello_demo.ahk`.
- P0-09: Window & monitor helpers — `core/WinGeom.ahk` (pure geometry:
  `ZoneToRect`, `ClipToWorkArea`, `ApplyBorderMargins`, `PickMonitor`) and
  `core/Win.ahk` (`Monitors` with DPI, `MonitorForWindow`, `GetFrameMargins`,
  `MoveTo`, `WaitFor`, `GetTopLevelFromPoint`, class/exe/title helpers). Tests
  in `tests/P0-09_win_test.ahk`.
- P1-01: Shell integration hooks — `shell-integration/pwsh.ps1` (prompt
  wrapper, atomic cwd publishing, OSC 9;9, exit cleanup),
  `shell-integration/bash.sh` (`PROMPT_COMMAND` hook using `/proc/$$/winpid`
  and `cygpath -w`), `shell-integration/cmd-notes.md`, and `core/Shell.ahk`
  (`Shell.ReadHookCwd` with dead-PID and PID-reuse staleness checks). Tests in
  `tests/P1-01_shell_test.ahk`.
- P1-02: Terminal context detection — `core/Uia.ahk` (isolated COM
  `IUIAutomation` wrapper with 150 ms time budget) and `core/ContextDetect.ahk`
  (`Context`, `ContextDetect.Capture` for cmd/PowerShell/Windows Terminal/conhost
  with `shell-hook > peb > title > none`, multi-tab ambiguity reporting, and
  `FindProjectRoot` marker walk-up). Tests in `tests/P1-02_context_test.ahk`.
- P1-03: Editor & Explorer context detection — extended `core/ContextDetect.ahk`
  with VS Code (`ParseVsCodeTitle` + integrated-terminal descendant shell
  resolution), JetBrains (`ParseJetBrainsTitle`), Explorer (`Shell.Application`
  COM `Document.Folder.Self.Path`), and `LanguageFromPath` extension mapping.
  Tests in `tests/P1-03_context_editors_test.ahk`.
- P1-04: Ports data collection — `modules/ports/Collector.ahk` (`GetExtendedTcpTable`
  / `GetExtendedUdpTable` IPv4/IPv6 collection, PID start-time caching, and
  cwd/parent/cmdline project attribution). Tests in
  `tests/P1-04_ports_collector_test.ahk`.
- P1-05: Ports module UI and actions — `modules/ports/Ports.ahk` (overlay rows
  with project attribution, preview pane with parent chain and cmdline,
  kill/kill-tree with critical-process double confirmation, open folder,
  copy PID/port, open in browser, refresh). Tests in
  `tests/P1-05_ports_module_test.ahk`.
