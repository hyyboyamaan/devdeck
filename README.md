# DevDeck

Open-source (MIT), single-process AutoHotkey v2 (64-bit) developer utility suite for Windows 10/11. Hotkey-summoned overlays share one UI shell, one context-detection engine, one process runner, and one config system.

**Privacy:** DevDeck runs 100% locally offline with **zero telemetry, analytics, or ads**.

## Features (v0.6)

- **Ports (`Ctrl+Alt+P`)**: Inspect listening TCP/UDP ports (IPv4 & IPv6) with owner process, parent chain, full command line, and automatic project-root attribution. Kill/kill-tree (with critical-process protection), open project folder, copy PID/port, or open in browser.
  - ![Ports overlay demo](docs/media/ports-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+P` opening Ports, filtering `:8123`, previewing the parent chain/cmdline, and opening the repo folder.)*
- **CommandDeck (`Ctrl+Alt+C`)**: Discover and run project commands from `package.json` (npm/pnpm/yarn/bun + workspaces), `Makefile`, `justfile`, `docker-compose.yml`, `Procfile`, `pyproject.toml`, `tox.ini`, `.vscode/tasks.json`, and `.devdeck.json`, ranked by pin & frecency, and run in Windows Terminal, injected terminal, or background.
  - ![CommandDeck overlay demo](docs/media/commanddeck-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+C` inside VS Code/WT, filtering a script, and launching it in a new tab.)*
- **ClipForge (`Ctrl+Alt+V`)**: Auto-detect clipboard formats (JSON, YAML, CSV, JWT, Base64, URL, timestamps, stack traces), transform, chain (`Ctrl+N`), paste-through, and open the Regex Tester / Unified Diff / Cron Explainer Utility Belt.
  - ![ClipForge overlay demo](docs/media/clipforge-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+V` decoding Base64 -> JSON prettify -> paste-through.)*
- **GitPulse (`Ctrl+Alt+G` / `Ctrl+Alt+Shift+G`)**: Ambient corner git status badge (branch, dirty count, ahead/behind), quick panel for branch switch/create, commit with templates, push/pull/fetch, stash push/pop, diff preview, PR/remote links, and concurrency-limited cross-repo status dashboard.
  - ![GitPulse overlay demo](docs/media/gitpulse-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+G` switching branches, previewing diff, and opening the cross-repo attention view.)*
- **Workspace (`Ctrl+Alt+W`)**: One-key project environment launcher (`terminal`, `editor`, `browser`, `url`, `docker`, `run`) with DPI-aware multi-monitor zone placement, layout capture to `.devdeck.json`, recent workspaces, and graceful close.
  - ![Workspace overlay demo](docs/media/workspace-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+W` launching terminal + editor + browser cleanly into configured monitor zones.)*
- **SnippetForge (`Ctrl+Alt+S`)**: VS Code `.code-snippets` & language-scoped snippet picker, clipboard-restoring expansion with `Tab`/`Shift+Tab`/`Esc` tab-stop navigation, prefix collision detection, and authoring from selection/clipboard.
  - ![SnippetForge overlay demo](docs/media/snippetforge-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+S` expanding a multi-stop snippet and tabbing through placeholders.)*
- **LogTail (`Ctrl+Alt+L`)**: Multi-source live file tailer with rotation/truncation detection, UTF-8/UTF-16 decoding, substring/regex/invert filtering across 50k lines, level detection, and timestamp jump.
  - ![LogTail viewer demo](docs/media/logtail-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+L` tailing two log files, filtering `ERROR`, and copying matching lines.)*
- **DocPeek (`Ctrl+Alt+D`)**: Search project markdown docs, offline DevDocs cache, MDN, and `tldr` from selected text or prompt; open in browser, preview in split pane, copy URL/code block, or insert example snippet directly into the editor.
  - ![DocPeek overlay demo](docs/media/docpeek-demo.gif) *(Placeholder: 5s GIF showing `Ctrl+Alt+D` looking up `asyncio.gather` and inserting the code block without leaving the editor.)*

## Requirements

- Windows 10 (22H2+) or Windows 11
- [AutoHotkey v2.0.x (64-bit)](https://www.autohotkey.com/) (`C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe`)

## Quick Start

1. Clone the repository:
   ```powershell
   git clone https://github.com/hyyboyamaan/devdeck.git
   cd devdeck
   ```
2. Run DevDeck:
   ```powershell
   & "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" devdeck.ahk
   ```
3. *(Optional)* Enable PowerShell/Bash `cwd` hooks for accurate terminal working-directory detection — see [docs/cwd-detection.md](docs/cwd-detection.md).
4. Press `Ctrl+Alt+P` to open **Ports**.

## Configuration

- Global config: `%APPDATA%\DevDeck\config.json` (JSON/JSONC)
- Per-repo override: `<repoRoot>\.devdeck.json`
- Logs & state: `%LOCALAPPDATA%\DevDeck\devdeck.log`

## Running Tests

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /ErrorStdOut tests\run.ahk
```

## Documentation

- [Architecture](docs/architecture.md)
- [Compatibility Matrix & FAQ](docs/compatibility.md)
- [Working Directory Detection](docs/cwd-detection.md)
- [SnippetForge Notes](docs/snippetforge.md)
- [Writing a ClipForge Transform](docs/writing-a-transform.md)
- [Security Policy](SECURITY.md)
- [Changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md)

## License

[MIT](LICENSE)
