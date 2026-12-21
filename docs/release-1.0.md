# DevDeck v1.0.0 Release Notes & Launch Checklist

## Highlights

DevDeck v1.0.0 brings all 8 developer overlay modules together in a single-process, offline-first, zero-telemetry AutoHotkey v2 (64-bit) runtime:

- **Ports (`Ctrl+Alt+P`)** — Live TCP/UDP port & process inspector with project attribution.
- **CommandDeck (`Ctrl+Alt+C`)** — Multi-source task runner (`package.json`, `Makefile`, `justfile`, `docker-compose.yml`, `Procfile`, `pyproject.toml`, `tox.ini`, `.vscode/tasks.json`, `.devdeck.json`) with frecency ranking.
- **ClipForge (`Ctrl+Alt+V`)** — Auto-detected clipboard transforms, chaining, paste-through, and Regex/Diff/Cron utility belt.
- **GitPulse (`Ctrl+Alt+G` / `Ctrl+Alt+Shift+G`)** — Ambient git corner badge, quick actions, and cross-repo attention dashboard.
- **Workspace (`Ctrl+Alt+W`)** — Multi-monitor project environment launcher, layout capture, and graceful close.
- **SnippetForge (`Ctrl+Alt+S`)** — VS Code `.code-snippets` & language-scoped snippet picker with `Tab`/`Shift+Tab` navigation and authoring.
- **LogTail (`Ctrl+Alt+L`)** — Multi-source live tailer with rotation/truncation detection and 50k-line regex filtering.
- **DocPeek (`Ctrl+Alt+D`)** — Project markdown, offline DevDocs cache, MDN, and `tldr` lookup with WebView2 / plain-text preview.

## Launch Checklist

1. Ensure `AutoHotkey64.exe /ErrorStdOut tests\run.ahk` passes 100%.
2. Run `pwsh -File scripts/build-release.ps1` to generate `dist/DevDeck-portable.zip`.
3. Record demo GIFs for `docs/media/*-demo.gif`.
4. Tag `v1.0.0` (`git tag v1.0.0 && git push origin v1.0.0`) so GitHub Actions builds and attaches release artifacts.
