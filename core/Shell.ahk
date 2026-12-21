#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SHELL INTEGRATION MODULE
; ============================================================
;
; Reads hook-published working directories from
; %LOCALAPPDATA%\DevDeck\cwd\<PID>.txt with liveness and
; PID-reuse staleness checks.
;
; Dependencies:
;   ProcInfo.ahk, Log.ahk
;
; Public interface:
;   Shell.ReadHookCwd(pid) -> String ("" if missing/stale/dead)
;
; ============================================================

class Shell {
    static CwdDir := EnvGet("LOCALAPPDATA") "\DevDeck\cwd"

    ; --------------------------------------------------------
    ; 1. READHOOKCWD - Read & validate hook-published cwd
    ; --------------------------------------------------------
    static ReadHookCwd(pid) {
        return this.ReadHookInfo(pid).path
    }

    static ReadHookInfo(pid) {
        empty := {path: "", timestampMs: 0}
        try {
            targetPid := Integer(pid)
        } catch {
            return empty
        }

        if (targetPid <= 0)
            return empty

        hookFile := this.CwdDir "\" targetPid ".txt"
        if !FileExist(hookFile)
            return empty

        ; Reject if process is no longer alive.
        if !ProcessExist(targetPid) {
            try FileDelete(hookFile)
            return empty
        }

        try {
            content := FileRead(hookFile, "UTF-8")
        } catch as e {
            Log.Warn("Shell.ReadHookCwd failed to read hook file", e.Message)
            return empty
        }

        parsed := this.ParseHookContent(content)
        if (parsed.path = "")
            return empty

        ; Reject if file predates the live process start time (PID reuse).
        proc := ProcInfo.Get(targetPid)
        if (proc.startTime > 0 && parsed.timestampMs > 0) {
            procStartMs := this.FileTimeToUnixMs(proc.startTime)
            if this.IsStaleForStartTime(parsed.timestampMs, procStartMs) {
                try FileDelete(hookFile)
                return empty
            }
        }

        return {path: this._StripTrailingSlash(parsed.path), timestampMs: parsed.timestampMs}
    }

    ; --------------------------------------------------------
    ; 2. PURE HELPERS (unit-tested)
    ; --------------------------------------------------------
    static ParseHookContent(content) {
        res := {path: "", timestampMs: 0}
        if (content = "")
            return res

        normalized := StrReplace(content, "`r`n", "`n")
        lines := StrSplit(normalized, "`n")
        if (lines.Length >= 1)
            res.path := Trim(lines[1])
        if (lines.Length >= 2) {
            tsText := Trim(lines[2])
            if (tsText != "" && IsInteger(tsText))
                res.timestampMs := Integer(tsText)
        }
        return res
    }

    static FileTimeToUnixMs(fileTime) {
        if (fileTime <= 116444736000000000)
            return 0
        return (fileTime - 116444736000000000) // 10000
    }

    static IsStaleForStartTime(hookTimestampMs, procStartUnixMs) {
        if (hookTimestampMs <= 0 || procStartUnixMs <= 0)
            return false
        return hookTimestampMs < procStartUnixMs
    }

    static _StripTrailingSlash(path) {
        if (StrLen(path) > 3 && SubStr(path, -1) = "\")
            return SubStr(path, 1, -1)
        return path
    }
}
