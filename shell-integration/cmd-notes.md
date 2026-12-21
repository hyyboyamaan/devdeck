# `cmd.exe` Working Directory Detection Notes

Unlike PowerShell, `cmd.exe`'s `cd` / `chdir` updates the OS process's real current working directory in its PEB (`RTL_USER_PROCESS_PARAMETERS.CurrentDirectory.DosPath`). DevDeck reads this directly via `ProcInfo.Get(pid).cwd`, so no file-publishing hook is required for `cmd.exe`.

## Optional Windows Terminal OSC 9;9 Prompt

If you want `cmd.exe` to also notify Windows Terminal of directory changes (for duplicate-tab cwd inheritance), set `PROMPT` in your environment or AutoRun script:

```bat
set PROMPT=$e]9;9;"$P"$e\$P$G
```

Note: `$e` emits ESC (`0x1B`), `$P` is the current drive and path, and `$G` is `>`.
