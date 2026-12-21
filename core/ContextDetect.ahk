#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CONTEXT DETECT MODULE - Terminals
; ============================================================
;
; Captures active window context: kind, shellPid, cwd, cwdSource,
; projectRoot, and terminal multi-tab ambiguity handling.
;
; Priority for cwd: shell-hook > peb > title > none.
;
; Dependencies:
;   Win.ahk, ProcInfo.ahk, Shell.ahk, Uia.ahk, Config.ahk, Log.ahk
;
; Public interface:
;   class Context { ... }
;   ContextDetect.Capture(hwnd?) -> Context
;
; ============================================================

class Context {
    hwnd := 0
    pid := 0
    exe := ""
    title := ""
    kind := "other"
    shellPid := 0
    cwd := ""
    cwdSource := "none"
    projectRoot := ""
    editor := ""
    filePath := ""
    language := ""
    ambiguous := false
    candidates := []
}

class ContextDetect {
    static DEFAULT_MARKERS := [
        ".git",
        "package.json",
        "pyproject.toml",
        "Makefile",
        "justfile",
        "docker-compose.yml",
        "docker-compose.yaml",
        ".devdeck.json"
    ]

    static _SHELL_EXES := Map(
        "cmd.exe", true,
        "powershell.exe", true,
        "pwsh.exe", true,
        "bash.exe", true,
        "sh.exe", true,
        "zsh.exe", true,
        "fish.exe", true,
        "nu.exe", true,
        "wsl.exe", true
    )

    static _TERMINAL_HOSTS := Map(
        "windowsterminal.exe", true,
        "openconsole.exe", true,
        "conhost.exe", true,
        "mintty.exe", true
    )

    ; --------------------------------------------------------
    ; 1. CAPTURE - Inspect foreground (or given) window
    ; --------------------------------------------------------
    static Capture(hwnd := "") {
        ctx := Context()
        try {
            if (hwnd = "" || hwnd = 0)
                hwnd := DllCall("GetForegroundWindow", "ptr")
            if (!hwnd || !DllCall("IsWindow", "ptr", hwnd, "int"))
                return ctx

            ctx.hwnd := hwnd
            ctx.title := Win.GetTitle(hwnd)
            ctx.exe := Win.GetExe(hwnd)
            ctx.pid := WinGetPID("ahk_id " hwnd)

            exeLower := StrLower(ctx.exe)
            if (this.IsShellExe(exeLower) || this._TERMINAL_HOSTS.Has(exeLower)) {
                ctx.kind := "terminal"
                this._DetectTerminalContext(ctx, exeLower)
            }

            if (ctx.cwd != "")
                ctx.projectRoot := this.FindProjectRoot(ctx.cwd)
        } catch as e {
            Log.Error("ContextDetect.Capture failed", e.Message)
        }
        return ctx
    }

    ; --------------------------------------------------------
    ; 2. TERMINAL RESOLUTION
    ; --------------------------------------------------------
    static _DetectTerminalContext(ctx, exeLower) {
        if (this.IsShellExe(exeLower)) {
            cand := this._InspectShellCandidate(ctx.pid, ctx.exe)
            if (cand.cwd != "") {
                ctx.shellPid := cand.pid
                ctx.cwd := cand.cwd
                ctx.cwdSource := cand.cwdSource
                return
            }
        } else {
            rawCands := this._FindTerminalShellCandidates(ctx.pid, exeLower)
            if (rawCands.Length = 1) {
                cand := this._InspectShellCandidate(rawCands[1].pid, rawCands[1].exe)
                ctx.shellPid := cand.pid
                if (cand.cwd != "") {
                    ctx.cwd := cand.cwd
                    ctx.cwdSource := cand.cwdSource
                    return
                }
            } else if (rawCands.Length > 1) {
                inspected := []
                for rc in rawCands
                    inspected.Push(this._InspectShellCandidate(rc.pid, rc.exe))

                tabTitle := (exeLower = "windowsterminal.exe")
                    ? Uia.GetSelectedTabTitle(ctx.hwnd, 150)
                    : ""

                picked := this.PickTerminalCandidate(inspected, tabTitle)
                ctx.candidates := picked.candidates
                ctx.ambiguous := picked.ambiguous

                if (!picked.ambiguous && IsObject(picked.candidate)) {
                    ctx.shellPid := picked.candidate.pid
                    ctx.cwd := picked.candidate.cwd
                    ctx.cwdSource := picked.candidate.cwdSource
                    return
                }

                ; Ambiguous: never silently guess.
                if (picked.ambiguous) {
                    ctx.cwd := ""
                    ctx.cwdSource := "none"
                    return
                }
            }
        }

        ; Fallback: parse clear path from window title.
        titlePath := this.ParseTitlePath(ctx.title)
        if (titlePath != "") {
            ctx.cwd := titlePath
            ctx.cwdSource := "title"
        }
    }

    static _FindTerminalShellCandidates(hostPid, exeLower) {
        all := ProcInfo.ListAll()
        byParent := Map()
        for entry in all {
            if !byParent.Has(entry.ppid)
                byParent[entry.ppid] := []
            byParent[entry.ppid].Push(entry)
        }

        candidates := []
        if !byParent.Has(hostPid)
            return candidates

        ; Direct children of hostPid: either shells themselves, or OpenConsole/conhost hosting a shell.
        for child in byParent[hostPid] {
            cExe := StrLower(child.exe)
            if (this.IsShellExe(cExe)) {
                candidates.Push(child)
            } else if (cExe = "openconsole.exe" || cExe = "conhost.exe") {
                if byParent.Has(child.pid) {
                    for gchild in byParent[child.pid] {
                        if this.IsShellExe(gchild.exe)
                            candidates.Push(gchild)
                    }
                }
            }
        }
        return candidates
    }

    static _InspectShellCandidate(pid, exe := "") {
        hook := Shell.ReadHookInfo(pid)
        if (hook.path != "") {
            return {
                pid: pid,
                exe: exe,
                cwd: hook.path,
                cwdSource: "shell-hook",
                hookTimestampMs: hook.timestampMs
            }
        }

        proc := ProcInfo.Get(pid)
        if (proc.cwd != "") {
            return {
                pid: pid,
                exe: exe != "" ? exe : proc.exe,
                cwd: proc.cwd,
                cwdSource: "peb",
                hookTimestampMs: 0
            }
        }

        return {
            pid: pid,
            exe: exe != "" ? exe : proc.exe,
            cwd: "",
            cwdSource: "none",
            hookTimestampMs: 0
        }
    }

    ; --------------------------------------------------------
    ; 3. PURE HELPERS (unit-tested)
    ; --------------------------------------------------------
    static IsShellExe(exeName) {
        return this._SHELL_EXES.Has(StrLower(String(exeName)))
    }

    static PickTerminalCandidate(candidates, selectedTabTitle := "") {
        if !(candidates is Array) || candidates.Length = 0
            return {ambiguous: false, candidate: "", candidates: []}

        if (candidates.Length = 1)
            return {ambiguous: false, candidate: candidates[1], candidates: candidates}

        ; Among multiple candidates, prefer the one with the most recent hook timestamp.
        bestTs := -1
        bestList := []
        for c in candidates {
            ts := (IsObject(c) && c.HasOwnProp("hookTimestampMs")) ? c.hookTimestampMs : 0
            if (ts > 0) {
                if (ts > bestTs) {
                    bestTs := ts
                    bestList := [c]
                } else if (ts = bestTs) {
                    bestList.Push(c)
                }
            }
        }

        if (bestList.Length = 1)
            return {ambiguous: false, candidate: bestList[1], candidates: candidates}

        return {ambiguous: true, candidate: "", candidates: candidates}
    }

    static ParseTitlePath(title) {
        if (title = "")
            return ""

        ; Match Windows drive path (e.g. C:\Users\dev\repo) or UNC path (\\srv\share\dir)
        if RegExMatch(title, '([A-Za-z]:\\[^<>:"/|?*]*|\\\\[^\\<>:"/|?*]+\\[^\\<>:"/|?*]+(?:\\[^<>:"/|?*]+)*)', &m) {
            cand := Trim(m[1])
            ; Strip common trailing decorations like " - pwsh" or " (admin)"
            cand := RegExReplace(cand, "\s+[-|]\s+.*$", "")
            cand := this._StripTrailingSlash(cand)
            ; Ignore executable paths like C:\Windows\System32\cmd.exe
            if RegExMatch(cand, "i)\.(exe|com|bat|cmd|ps1)$")
                return ""
            return cand
        }
        return ""
    }

    static FindProjectRoot(startDir, markers := "") {
        if (startDir = "")
            return ""

        markerList := (markers is Array && markers.Length > 0)
            ? markers
            : this._GetConfiguredMarkers()

        cur := this._StripTrailingSlash(startDir)
        loop 32 {
            if (cur = "")
                break

            for marker in markerList {
                if (InStr(marker, "*")) {
                    if FileExist(cur "\" marker)
                        return cur
                } else if (FileExist(cur "\" marker) || DirExist(cur "\" marker)) {
                    return cur
                }
            }

            ; Drive root check (e.g. C:\)
            if (StrLen(cur) <= 3 && SubStr(cur, 2, 1) = ":")
                break

            SplitPath(cur, , &parent)
            if (parent = "" || parent = cur)
                break
            cur := this._StripTrailingSlash(parent)
        }
        return ""
    }

    static _GetConfiguredMarkers() {
        try {
            cfg := Config.Global()
            if (cfg.Has("project_markers") && cfg["project_markers"] is Array && cfg["project_markers"].Length > 0)
                return cfg["project_markers"]
        }
        return this.DEFAULT_MARKERS
    }

    static _StripTrailingSlash(path) {
        if (StrLen(path) > 3 && SubStr(path, -1) = "\")
            return SubStr(path, 1, -1)
        return path
    }
}
