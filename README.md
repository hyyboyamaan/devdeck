# DevDeck

**DevDeck** is an open-source (MIT), single-process **AutoHotkey v2 (64-bit)** developer command center for **Windows 10 and Windows 11**. Summon fast, keyboard-first overlays from anywhere—inside Windows Terminal, PowerShell, VS Code, JetBrains IDEs, or your browser—powered by one shared UI shell, one native context-detection engine, one process runner, and one JSON/JSONC configuration system.

- **100% Local & Offline-First:** Zero telemetry, zero analytics, zero ads, and no background network calls.
- **Context-Aware:** Automatically detects the active window's working directory (`cwd`), project root, shell PID, and language.
- **Single Process, Low Overhead:** One `AutoHotkey64.exe` process with per-monitor DPI awareness and instant fuzzy filtering.

---

## Features

| Module | Default Hotkey | What It Does |
| --- | --- | --- |
| **Ports** | `Ctrl+Alt+P` | Inspect live listening TCP/UDP ports (IPv4 & IPv6) with owning process, parent chain, command line, and automatic project-root attribution. Kill/kill-tree (with critical-process protection), open repo folder, copy PID/port, or open `localhost` in browser. |
| **CommandDeck** | `Ctrl+Alt+C` | Auto-discover and run project scripts/tasks from `package.json` (`npm`/`pnpm`/`yarn`/`bun` + workspaces), `Makefile`, `justfile`, `docker-compose.yml`, `Procfile`, `pyproject.toml`, `tox.ini`, `.vscode/tasks.json`, and `.devdeck.json`, ranked by pin & frecency. |
| **ClipForge** | `Ctrl+Alt+V` | Auto-detect 19+ clipboard formats (JSON, YAML, CSV, JWT, Base64, URL, timestamps, stack traces, etc.), transform, chain (`Ctrl+N`), paste-through, and launch the Regex Tester, Unified Diff, and Cron Explainer Utility Belt. |
| **GitPulse** | `Ctrl+Alt+G` | Ambient corner git status badge (branch, dirty count, ahead/behind) plus a quick panel for branch switch/create, commit with templates, push/pull/fetch, stash push/pop, diff preview, PR/remote links, and `CONFIRM`-guarded destructive ops. |
| **Cross-Repo Status** | `Ctrl+Alt+Shift+G` | Concurrency-limited, cancellable status scan across configured repositories and scan directories, sorted by dirty/behind/ahead attention score, with fetch-all and open-in-terminal/editor actions. |
| **Workspace** | `Ctrl+Alt+W` | One-key project environment launcher (`terminal`, `editor`, `browser`, `url`, `docker`, `run`) with DPI-aware multi-monitor zone placement, layout capture to `.devdeck.json`, recent workspaces, and graceful window close. |
| **SnippetForge** | `Ctrl+Alt+S` | VS Code `.code-snippets` and language-scoped snippet picker with clipboard-restoring expansion, `Tab`/`Shift+Tab`/`Esc` tab-stop navigation, prefix collision detection, and authoring from selection/clipboard. |
| **LogTail** | `Ctrl+Alt+L` | Multi-source live file tailer with shared-read locking, rotation/truncation detection, UTF-8/UTF-16 decoding, substring/regex/invert filtering across 50k lines, level detection, and timestamp jump. |
| **DocPeek** | `Ctrl+Alt+D` | Search project markdown docs, offline DevDocs cache, and MDN from selected text or prompt; open in browser, preview in split pane, copy URL/code block, or insert example snippets into your editor. |

---

## Requirements

- **OS:** Windows 10 (22H2+) or Windows 11
- **Runtime:** [AutoHotkey v2.0.x (64-bit)](https://www.autohotkey.com/) (`AutoHotkey64.exe`)
- **Optional:**
  - [Windows Terminal](https://aka.ms/terminal) (`wt.exe`) for tab/split-pane launches
  - `git` on `PATH` for **GitPulse** and **Cross-Repo Status**
  - Microsoft Edge WebView2 Runtime for **DocPeek** rich HTML rendering (plain-text fallback is built in)

---

## Installation & Setup

### Option 1: Run from Source (Recommended)

1. Clone the repository:
   ```powershell
   git clone https://github.com/hyyboyamaan/devdeck.git
   cd devdeck
   ```
2. Launch DevDeck with 64-bit AutoHotkey v2:
   ```powershell
   & "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" devdeck.ahk
   ```
3. Look for the **DevDeck** icon in your Windows system tray.

### Option 2: Portable Package

Build an installer-less portable package (uses `config.json` next to the script/exe when `portable.flag` is present):

```powershell
pwsh -File scripts\build-release.ps1
```

This creates `dist\DevDeck-portable.zip` (and `DevDeck.exe` if `Ahk2Exe.exe` is installed).

### Optional: Shell Integration (Recommended for Terminal `cwd` Detection)

To give DevDeck instant, exact working-directory tracking inside PowerShell or Git Bash, source the prompt hook in your shell profile:

- **PowerShell (`$PROFILE`):**
  ```powershell
  . "C:\path\to\devdeck\shell-integration\pwsh.ps1"
  ```
- **Git Bash (`~/.bashrc`):**
  ```bash
  source "/c/path/to/devdeck/shell-integration/bash.sh"
  ```

See [docs/cwd-detection.md](docs/cwd-detection.md) for how shell hooks, PEB inspection, UI Automation, and window-title fallbacks work together.

---

## Complete Control Guide

### Global Hotkeys

| Shortcut | Action / Module |
| --- | --- |
| `Ctrl+Alt+P` | Open **Ports** |
| `Ctrl+Alt+C` | Open **CommandDeck** |
| `Ctrl+Alt+V` | Open **ClipForge** |
| `Ctrl+Alt+G` | Open **GitPulse** (current repository) |
| `Ctrl+Alt+Shift+G` | Open **Cross-Repo Status** |
| `Ctrl+Alt+W` | Open **Workspace** |
| `Ctrl+Alt+S` | Open **SnippetForge** |
| `Ctrl+Alt+L` | Open **LogTail** |
| `Ctrl+Alt+D` | Open **DocPeek** |

All hotkeys can be overridden or disabled per module in `%APPDATA%\DevDeck\config.json`.

### Shared Overlay Navigation

| Key | Behavior |
| --- | --- |
| Type anywhere | Instant fuzzy search across title, subtitle, and tags |
| `Up` / `Down` | Move selection up or down |
| `PgUp` / `PgDn` | Jump selection by page |
| `Home` / `End` | Jump to first or last result |
| `Enter` | Run the primary action for the selected item |
| `Ctrl+K` | Open the secondary action menu for the selected item |
| `Esc` | Close the overlay and restore focus to your previous window |

### Module-Specific Controls

- **Ports:** `Enter` opens/focuses project or copies port; `Ctrl+K` accesses **Kill Process**, **Kill Process Tree** (with double confirmation for critical system processes), **Copy PID**, **Open in Browser**, and **Open Project Folder**.
- **CommandDeck:** `Enter` runs in Windows Terminal (`new-tab`), `Ctrl+K` lets you **Inject into Active Terminal**, **Run in Background**, or **Pin/Unpin** commands.
- **ClipForge:** `Enter` transforms and pastes back into the previous window (restoring clipboard when appropriate); `Ctrl+N` chains the output into another transform.
- **GitPulse:** Destructive actions (`reset --hard`, force-push, delete branch) are disabled unless `enable_destructive: true` is set and require typing `CONFIRM`.
- **SnippetForge:** During an active snippet session in the target editor, `Tab` advances to the next tab stop, `Shift+Tab` goes back, and `Esc` exits snippet mode.
- **LogTail:** Toggle **Regex**, **Case**, **Invert**, and **Auto-scroll** live; invalid regex patterns display inline without crashing; click **Copy Matching** to copy filtered lines.
- **DocPeek:** Captures selected text (or prompts if empty); `Enter` opens in browser/file, `Ctrl+O` opens split preview, `Ctrl+U` copies URL, `Ctrl+B` copies code block, `Ctrl+I` inserts snippet into your editor.

### System Tray Menu

Right-click the **DevDeck** tray icon to:
- Launch any enabled module directly
- **Open config** (`%APPDATA%\DevDeck\config.json`)
- **Open log folder** (`%LOCALAPPDATA%\DevDeck\`)
- **Reload** or **Exit** DevDeck

---

## Configuration

- **Global config:** `%APPDATA%\DevDeck\config.json` (JSON or JSONC with `//` comments & trailing commas)
- **Portable config:** `config.json` next to `devdeck.ahk` / `DevDeck.exe` (when `portable.flag` exists)
- **Per-project config:** `<repoRoot>\.devdeck.json`

Example `config.json`:

```jsonc
{
  "shell": "pwsh",
  "theme": "auto",
  "check_updates": false,
  "modules": {
    "ports": { "enabled": true, "hotkey": "^!p" },
    "gitpulse": { "enabled": true, "enable_destructive": false },
    "crossrepo": {
      "scan_dirs": ["C:\\Users\\you\\Projects"],
      "max_concurrency": 4
    }
  }
}
```

---

## Privacy & Security

- **Offline-first & zero telemetry:** DevDeck never phones home, never collects analytics, and contains no ads.
- **Network calls happen only when you ask for them:**
  - **DocPeek** querying MDN or downloading uncached DevDocs indexes (never in offline mode).
  - **Update check** only if you explicitly set `"check_updates": true` (off by default).
- See [SECURITY.md](SECURITY.md) for vulnerability reporting.

---

## Running Tests

```powershell
cd devdeck
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /ErrorStdOut tests\run.ahk
```

To run a filtered subset:

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /ErrorStdOut tests\run.ahk --filter P5-01
```

---

## Documentation

- [Architecture Overview](docs/architecture.md)
- [Compatibility Matrix, Troubleshooting & Antivirus FAQ](docs/compatibility.md)
- [Working Directory Detection](docs/cwd-detection.md)
- [SnippetForge Notes & Limitations](docs/snippetforge.md)
- [ClipForge Detection Rules](docs/clipforge-detection.md)
- [Writing a ClipForge Transform](docs/writing-a-transform.md)
- [v1.0.0 Release Notes](docs/release-1.0.md)
- [Changelog](CHANGELOG.md)
- [Third-Party Licenses](THIRD_PARTY.md)
- [Contributing](CONTRIBUTING.md)

---

## License

[MIT](LICENSE)
