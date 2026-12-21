# Compatibility Matrix, Troubleshooting & FAQ

## Supported Environments

| Component | Target | Status / Notes |
| --- | --- | --- |
| **OS** | Windows 10 (22H2+), Windows 11 | Supported (`AutoHotkey64.exe` v2.0.x) |
| **Terminals** | Windows Terminal (`wt.exe`), PowerShell 5.1 / 7 (`pwsh`), `cmd.exe`, Git Bash | First-class (`shell-hook`, PEB, UIA, title `cwd` detection) |
| **Editors** | VS Code (`Code.exe`), JetBrains IDEs, Vim/Neovim | Title + workspace `cwd` and `language` detection |
| **DPI / Monitors** | Single & multi-monitor, mixed DPI (100% / 125% / 150%) | Per-monitor DPI awareness (`-4`) + DWM frame-bounds compensation |
| **WebView2** | Microsoft Edge WebView2 Runtime | Optional for DocPeek; plain-text fallback when unavailable |

## Troubleshooting

1. **Terminal `cwd` shows "unknown"**:
   - Install the prompt hook from `shell-integration/pwsh.ps1` or `shell-integration/bash.sh` (see [docs/cwd-detection.md](cwd-detection.md)).
   - Elevated (Administrator) terminals cannot be read by a non-elevated DevDeck via PEB; use shell hooks or run DevDeck elevated if required.
2. **Hotkey conflict warning on startup**:
   - Another app or DevDeck module already owns that shortcut. Override or disable it in `%APPDATA%\DevDeck\config.json` or via `SettingsUI`.
3. **SnippetForge tab stops drift after typing**:
   - See [docs/snippetforge.md](snippetforge.md) for offset calculation notes and per-app profiles.
4. **Logs & Diagnostics**:
   - Inspect `%LOCALAPPDATA%\DevDeck\devdeck.log` (automatically rotated at ~1 MB, 3 files kept).

## FAQ: Antivirus False Positives on Compiled AutoHotkey Binaries

Compiled `.exe` builds created with `Ahk2Exe.exe` bundle the AutoHotkey interpreter stub, which some heuristic antivirus scanners flag as a false positive.
- **Workaround:** Run DevDeck directly from source (`AutoHotkey64.exe devdeck.ahk`) using the signed official AutoHotkey v2 runtime, or use the portable source package built by `scripts/build-release.ps1`.
- All source code is open-source (MIT) and inspects zero network telemetry.
