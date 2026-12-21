#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK COMMANDDECK RUNNER
; ============================================================
; Modes:
;   - spawn (default): Windows Terminal new-tab or standalone shell
;   - inject: paste command into focused terminal (with cwd guard)
;   - background: hidden Exec.Capture with TrayTip exit status
; ============================================================

class CommandRunner {
    static HasWindowsTerminal() {
        return FileExist(EnvGet("LOCALAPPDATA") "\Microsoft\WindowsApps\wt.exe") != ""
    }

    static QuotePwsh(text) {
        return "'" StrReplace(String(text), "'", "''") "'"
    }

    static QuoteBash(text) {
        return "'" StrReplace(String(text), "'", "'\''") "'"
    }

    static QuoteCmdPath(path) {
        return '"' StrReplace(String(path), '"', '""') '"'
    }

    static BuildShellInvocation(cmd, shell := "pwsh") {
        s := StrLower(String(shell))
        switch s {
            case "pwsh":
                return "pwsh.exe -NoExit -Command " this.QuotePwsh(cmd)
            case "powershell":
                return "powershell.exe -NoExit -Command " this.QuotePwsh(cmd)
            case "bash":
                inner := cmd "; exec bash"
                return "bash.exe -c " this.QuoteBash(inner)
            default: ; "cmd"
                return 'cmd.exe /k "' cmd '"'
        }
    }

    static BuildSpawnCommand(cmd, cwd, shell := "pwsh", hasWt := true) {
        shellCmd := this.BuildShellInvocation(cmd, shell)
        if (hasWt) {
            dirPart := cwd != "" ? ("-d " this.QuoteCmdPath(cwd) " ") : ""
            return "wt.exe -w 0 new-tab " dirPart shellCmd
        }
        return shellCmd
    }

    static CanInject(ctx, targetCwd, force := false) {
        if (force)
            return true
        if !IsObject(ctx) || ctx.kind != "terminal"
            return false
        if (targetCwd = "" || ctx.cwd = "")
            return false
        return StrLower(RTrim(ctx.cwd, "\")) = StrLower(RTrim(targetCwd, "\"))
    }

    static Run(cmdObj, ctx := "", mode := "spawn", opts := "") {
        cmd := IsObject(cmdObj) ? cmdObj.command : String(cmdObj)
        cwd := (IsObject(cmdObj) && cmdObj.HasOwnProp("cwd")) ? cmdObj.cwd : ""
        shell := (IsObject(opts) && opts.HasOwnProp("shell")) ? opts.shell : this._GetPreferredShell()

        switch StrLower(mode) {
            case "inject":
                return this._RunInject(cmd, cwd, ctx, opts)
            case "background":
                return this._RunBackground(cmd, cwd)
            default:
                hasWt := (IsObject(opts) && opts.HasOwnProp("hasWt")) ? opts.hasWt : this.HasWindowsTerminal()
                full := this.BuildSpawnCommand(cmd, cwd, shell, hasWt)
                return Exec.Spawn(full, {cwd: cwd, hidden: false})
        }
    }

    static _RunInject(cmd, cwd, ctx, opts) {
        force := (IsObject(opts) && opts.HasOwnProp("force")) ? opts.force : false
        if !this.CanInject(ctx, cwd, force) {
            r := MsgBox("Focused window cwd (" (IsObject(ctx) ? ctx.cwd : "unknown") ") does not match command cwd (" cwd ").`nInject anyway?", "DevDeck - Confirm Inject", "YesNo Icon? Default2")
            if (r != "Yes")
                return false
        }

        savedClip := ClipboardAll()
        try {
            A_Clipboard := cmd
            ClipWait(1)
            if (IsObject(ctx) && ctx.hwnd && DllCall("IsWindow", "ptr", ctx.hwnd, "int"))
                WinActivate("ahk_id " ctx.hwnd)
            Send("^v{Enter}")
            Sleep(80)
        } finally {
            A_Clipboard := savedClip
        }
        return true
    }

    static _RunBackground(cmd, cwd) {
        res := Exec.Capture('cmd.exe /c "' cmd '"', {cwd: cwd, timeoutMs: 30000})
        status := res.timedOut ? "timed out" : ("exit " res.exitCode)
        try TrayTip("Command finished (" status "): " cmd, "DevDeck CommandDeck", res.exitCode = 0 ? 1 : 3)
        return res
    }

    static _GetPreferredShell() {
        try {
            modCfg := Config.Module("commanddeck")
            if (modCfg.Has("shell") && modCfg["shell"] != "")
                return String(modCfg["shell"])
        }
        return "pwsh"
    }
}
