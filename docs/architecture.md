# DevDeck Architecture

DevDeck is a single-process AutoHotkey v2 (64-bit) application (`devdeck.ahk`).

## Core Layer (`core/`)

- **`Json.ahk`**: Facade over vendored `lib/JSON.ahk` with JSONC comment/trailing-comma tolerance.
- **`Log.ahk`**: Rotating file logger (`%LOCALAPPDATA%\DevDeck\devdeck.log`, ~1 MB, 3 files kept).
- **`Config.ahk`**: Layered JSON/JSONC configuration (`Defaults < Global < Project`).
- **`Exec.ahk`**: Hidden `CreateProcessW` runner (`Capture` and `Spawn`) with `CREATE_NO_WINDOW`, timeouts, `cwd`, `env`, and `stdin`.
- **`ProcInfo.ahk`**: Native Win32 process inspector (`CreateToolhelp32Snapshot`, `QueryFullProcessImageNameW`, `GetProcessTimes`, 64-bit & 32-bit WOW64 PEB reads).
- **`Fuzzy.ahk`**: Smart-case subsequence matcher with word-start/camelCase/path bonuses and native `InStr`/`Sort` fast paths (`< 50 ms` on 5k items).
- **`Overlay.ahk`**: Shared borderless always-on-top UI shell (`Edit` + `ListView` + optional preview pane + `Ctrl+K` action menu + DPI-aware monitor centering).
- **`Registry.ahk`**: Module registration, config-driven hotkey binding, conflict detection, and tray menu management.
- **`WinGeom.ahk` / `Win.ahk`**: Pure monitor/zone geometry and DWM border-compensated window placement.
- **`Shell.ahk` / `Uia.ahk` / `ContextDetect.ahk`**: Active-window context engine (`terminal`, `editor`, `explorer`) with `projectRoot` marker walk-up.

## Modules (`modules/`)

Each module extends `Module` (`name`, `title`, `defaultHotkey`, `Init(cfg)`, `Invoke(ctx)`) and renders `Item`s through `Overlay.Show(...)`.
