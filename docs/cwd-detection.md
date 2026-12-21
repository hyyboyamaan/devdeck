# Working Directory (`cwd`) Detection

Windows does not provide a single reliable API for every shell's current directory. In particular, PowerShell's `Set-Location` (`cd`) updates PowerShell's internal provider state **without** updating the OS process's PEB working directory.

## Resolution Priority

DevDeck's `ContextDetect.Capture()` resolves terminal `cwd` in strict priority order and records `cwdSource`:

1. **`shell-hook`**: Reads `%LOCALAPPDATA%\DevDeck\cwd\<PID>.txt` published by DevDeck's prompt hook. Rejects files whose process is dead or whose timestamp predates the live process's `startTime` (PID reuse).
2. **`peb`**: Reads `RTL_USER_PROCESS_PARAMETERS.CurrentDirectory.DosPath` from the process PEB via `ProcInfo.Get(pid)`. Accurate for `cmd.exe` and native processes; reflects launch directory only for unhooked PowerShell.
3. **`title`**: Extracts a clear directory path from the window title when available.
4. **`none`**: Reported explicitly when unresolved or when a multi-tab terminal (e.g., unhooked Windows Terminal) has ambiguous candidate shells.

## Installing Shell Hooks

### PowerShell (`pwsh.ps1`)
Add to your `$PROFILE`:
```powershell
. "C:\path\to\devdeck\shell-integration\pwsh.ps1"
```

### Git Bash (`bash.sh`)
Add to your `~/.bashrc`:
```bash
source "/c/path/to/devdeck/shell-integration/bash.sh"
```

### `cmd.exe`
No file hook is required (`cmd.exe` updates its OS PEB cwd). See [shell-integration/cmd-notes.md](../shell-integration/cmd-notes.md) for optional Windows Terminal OSC `9;9` prompt configuration.
