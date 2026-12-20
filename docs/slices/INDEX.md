# DevDeck: slice prompt pack

54 self-contained prompts, one per slice, generated from `devdeck-execution-plan.md`. Each file can be pasted into a fresh coding-agent session on its own.

## How to run them

1. One slice = one agent session = one branch (`slice/P0-05`) = one commit. Merge only after the slice's tests pass and you have skimmed the diff.
2. Run slices in ID order unless the Depends column allows otherwise. After P0-01, slices P0-02, P0-03 and P0-09 are independent of each other and can run in parallel (separate branches, merge one at a time); P0-06 can start once P0-03 is merged.
3. Do not start a phase until the previous phase's release-prep slice is merged. Tag releases after P1-06 (v0.1), P2-07 (v0.2), P3-08 (v0.3), P4-08 (v0.4), P5-07 (v0.5), P6-03 (v0.6), P7-06 (v1.0).
4. Treat the agent's final report as a claim, not proof: run `AutoHotkey64.exe tests\run.ahk` yourself and walk the manual checklist in `tests/manual/<ID>.md`.
5. First real risk gate: after P0-05 and P1-01/P1-02, manually verify cwd detection in cmd, PowerShell (hooked), Git Bash and Windows Terminal before building anything on top.

## Slices

| ID | Title | Depends | File |
|---|---|---|---|
| P0-01 | Repo bootstrap | - | `P0-01_repo-bootstrap.md` |
| P0-02 | Core utilities: Log, Json, Config | P0-01 | `P0-02_core-utilities-log-json-config.md` |
| P0-03 | Test harness | P0-01 | `P0-03_test-harness.md` |
| P0-04 | Exec (process runner) | P0-02, P0-03 | `P0-04_exec-process-runner.md` |
| P0-05 | ProcInfo (native process inspection) | P0-04 | `P0-05_procinfo-native-process-inspection.md` |
| P0-06 | Fuzzy matcher | P0-03 | `P0-06_fuzzy-matcher.md` |
| P0-07 | Overlay shell (UI) | P0-02, P0-06 | `P0-07_overlay-shell-ui.md` |
| P0-08 | Registry and tray | P0-02, P0-07 | `P0-08_registry-and-tray.md` |
| P0-09 | Win helpers (windows, monitors) | P0-01 | `P0-09_win-helpers-windows-monitors.md` |
| P1-01 | Shell integration hooks (cwd publishing) | P0-02 | `P1-01_shell-integration-hooks-cwd-publishing.md` |
| P1-02 | ContextDetect: terminals | P0-05, P1-01 | `P1-02_contextdetect-terminals.md` |
| P1-03 | ContextDetect: editors and Explorer | P1-02 | `P1-03_contextdetect-editors-and-explorer.md` |
| P1-04 | Ports: data collection | P0-05 | `P1-04_ports-data-collection.md` |
| P1-05 | Ports: module UI and actions | P0-08, P1-04 | `P1-05_ports-module-ui-and-actions.md` |
| P1-06 | v0.1 release prep | P1-05 | `P1-06_v0-1-release-prep.md` |
| P2-01 | Parser framework + package.json | P0-03 | `P2-01_parser-framework-package-json.md` |
| P2-02 | Parsers: Makefile and justfile | P2-01 | `P2-02_parsers-makefile-and-justfile.md` |
| P2-03 | Parsers: docker-compose and Procfile | P2-01 | `P2-03_parsers-docker-compose-and-procfile.md` |
| P2-04 | Parsers: pyproject, tasks.json, poetry/hatch/PDM scripts | P2-01 | `P2-04_parsers-pyproject-tasks-json-poetry-hatch-pdm-scripts.md` |
| P2-05 | Runner: spawn into the right shell | P1-02, P0-04 | `P2-05_runner-spawn-into-the-right-shell.md` |
| P2-06 | CommandDeck module | P2-01, P2-02, P2-03, P2-04, P2-05, P0-08 | `P2-06_commanddeck-module.md` |
| P2-07 | v0.2 release prep | P2-06 | `P2-07_v0-2-release-prep.md` |
| P3-01 | Transform registry and plugin format | P0-08 | `P3-01_transform-registry-and-plugin-format.md` |
| P3-02 | Detection layer | P3-01 | `P3-02_detection-layer.md` |
| P3-03 | Transforms: encoding and text | P3-01 | `P3-03_transforms-encoding-and-text.md` |
| P3-04 | Transforms: JSON, YAML, CSV | P3-01, P0-02 | `P3-04_transforms-json-yaml-csv.md` |
| P3-05 | Transforms: JSON -> types, JWT, time | P3-04 | `P3-05_transforms-json-types-jwt-time.md` |
| P3-06 | Utility belt: regex tester, diff, cron | P0-07 | `P3-06_utility-belt-regex-tester-diff-cron.md` |
| P3-07 | ClipForge module + paste-through | P3-02, P3-03, P3-04, P3-05, P3-06 | `P3-07_clipforge-module-paste-through.md` |
| P3-08 | v0.3 release prep | P3-07 | `P3-08_v0-3-release-prep.md` |
| P4-01 | Git service layer | P0-04, P1-02 | `P4-01_git-service-layer.md` |
| P4-02 | Ambient widget | P4-01, P1-02 | `P4-02_ambient-widget.md` |
| P4-03 | Quick panel actions | P4-01, P0-07 | `P4-03_quick-panel-actions.md` |
| P4-04 | Cross-repo status | P4-01 | `P4-04_cross-repo-status.md` |
| P4-05 | Workspace: model and config | P0-09, P0-04 | `P4-05_workspace-model-and-config.md` |
| P4-06 | Workspace: launcher and placement engine | P4-05, P2-05 | `P4-06_workspace-launcher-and-placement-engine.md` |
| P4-07 | Workspace: session capture and persistence | P4-06 | `P4-07_workspace-session-capture-and-persistence.md` |
| P4-08 | v0.4 release prep | P4-07 | `P4-08_v0-4-release-prep.md` |
| P5-01 | Snippet format parser | P0-02 | `P5-01_snippet-format-parser.md` |
| P5-02 | Snippet sources and language scope | P5-01, P1-03 | `P5-02_snippet-sources-and-language-scope.md` |
| P5-03 | Expansion engine + placeholder navigation | P5-01, P0-08 | `P5-03_expansion-engine-placeholder-navigation.md` |
| P5-04 | SnippetForge overlay + authoring | P5-03 | `P5-04_snippetforge-overlay-authoring.md` |
| P5-05 | LogTail engine | P0-04 | `P5-05_logtail-engine.md` |
| P5-06 | LogTail UI | P5-05, P0-07 | `P5-06_logtail-ui.md` |
| P5-07 | v0.5 release prep | P5-06 | `P5-07_v0-5-release-prep.md` |
| P6-01 | Docs sources and cache | P0-04 | `P6-01_docs-sources-and-cache.md` |
| P6-02 | WebView2 overlay | P6-01, P0-07 | `P6-02_webview2-overlay.md` |
| P6-03 | DocPeek module | P6-02 | `P6-03_docpeek-module.md` |
| P7-01 | Settings UI | earlier phases | `P7-01_settings-ui.md` |
| P7-02 | Installer-less distribution and autostart | earlier phases | `P7-02_installer-less-distribution-and-autostart.md` |
| P7-03 | Resilience pass | earlier phases | `P7-03_resilience-pass.md` |
| P7-04 | Compatibility matrix and docs | earlier phases | `P7-04_compatibility-matrix-and-docs.md` |
| P7-05 | CI | earlier phases | `P7-05_ci.md` |
| P7-06 | v1.0 release | earlier phases | `P7-06_v1-0-release.md` |
