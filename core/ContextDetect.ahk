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

    static _VSCODE_EXES := Map(
        "code.exe", true,
        "code - insiders.exe", true,
        "vscodium.exe", true,
        "cursor.exe", true
    )

    static _JETBRAINS_EXES := Map(
        "idea64.exe", true,
        "pycharm64.exe", true,
        "webstorm64.exe", true,
        "clion64.exe", true,
        "goland64.exe", true,
        "rider64.exe", true,
        "rustrover64.exe", true,
        "phpstorm64.exe", true,
        "datagrip64.exe", true,
        "rubymine64.exe", true
    )

    static _LANG_BY_EXT := Map(
        "ahk", "ahk",
        "ps1", "powershell",
        "psm1", "powershell",
        "py", "python",
        "js", "javascript",
        "mjs", "javascript",
        "cjs", "javascript",
        "jsx", "javascriptreact",
        "ts", "typescript",
        "tsx", "typescriptreact",
        "json", "json",
        "jsonc", "jsonc",
        "md", "markdown",
        "yml", "yaml",
        "yaml", "yaml",
        "toml", "toml",
        "rs", "rust",
        "go", "go",
        "cs", "csharp",
        "cpp", "cpp",
        "cc", "cpp",
        "cxx", "cpp",
        "hpp", "cpp",
        "c", "c",
        "h", "c",
        "java", "java",
        "sh", "shellscript",
        "bash", "shellscript",
        "html", "html",
        "htm", "html",
        "css", "css",
        "scss", "scss",
        "sql", "sql",
        "xml", "xml"
    )

    ; --------------------------------------------------------
    ; 1. CAPTURE - Inspect foreground (or given) window
    ; --------------------------------------------------------
    static Capture(hwnd := "") {
        ctx := Context()
        try {
            if (hwnd = "" || hwnd = 0) {
                hwnd := DllCall("GetForegroundWindow", "ptr")
                if (!hwnd || !DllCall("IsWindow", "ptr", hwnd, "int"))
                    return ctx
            } else if (!WinExist("ahk_id " hwnd) || !DllCall("IsWindow", "ptr", hwnd, "int")) {
                return ctx
            }

            ctx.hwnd := hwnd
            ctx.title := Win.GetTitle(hwnd)
            ctx.exe := Win.GetExe(hwnd)
            ctx.pid := WinGetPID("ahk_id " hwnd)

            exeLower := StrLower(ctx.exe)
            if (this.IsShellExe(exeLower) || this._TERMINAL_HOSTS.Has(exeLower)) {
                ctx.kind := "terminal"
                this._DetectTerminalContext(ctx, exeLower)
            } else if (this._VSCODE_EXES.Has(exeLower)) {
                ctx.kind := "editor"
                ctx.editor := "vscode"
                this._DetectVsCodeContext(ctx)
            } else if (this._JETBRAINS_EXES.Has(exeLower)) {
                ctx.kind := "editor"
                ctx.editor := "jetbrains"
                this._DetectJetBrainsContext(ctx)
            } else if (exeLower = "explorer.exe") {
                ctx.kind := "explorer"
                this._DetectExplorerContext(ctx)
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
    ; 2B. EDITOR & EXPLORER RESOLUTION
    ; --------------------------------------------------------
    static _DetectVsCodeContext(ctx) {
        parsed := this.ParseVsCodeTitle(ctx.title)
        if (parsed.filePath != "") {
            ctx.filePath := parsed.filePath
            ctx.language := this.LanguageFromPath(parsed.filePath)
        }

        ; Look for integrated terminal shells among Code.exe descendants.
        shells := this._FindDescendantShells(ctx.pid)
        if (shells.Length >= 1) {
            inspected := []
            for s in shells
                inspected.Push(this._InspectShellCandidate(s.pid, s.exe))

            picked := this.PickTerminalCandidate(inspected)
            if (!picked.ambiguous && IsObject(picked.candidate)) {
                ctx.shellPid := picked.candidate.pid
                if (picked.candidate.cwd != "") {
                    ctx.cwd := picked.candidate.cwd
                    ctx.cwdSource := picked.candidate.cwdSource
                }
            } else if (picked.ambiguous) {
                ctx.candidates := picked.candidates
                ctx.ambiguous := true
            }
        }

        if (ctx.cwd = "" && parsed.workspace != "") {
            if DirExist(parsed.workspace) {
                ctx.cwd := this._StripTrailingSlash(parsed.workspace)
                ctx.cwdSource := "editor-workspace"
            }
        }

        if (ctx.cwd = "" && parsed.filePath != "" && InStr(parsed.filePath, "\")) {
            SplitPath(parsed.filePath, , &dir)
            if (dir != "" && DirExist(dir)) {
                ctx.cwd := this._StripTrailingSlash(dir)
                ctx.cwdSource := "editor-workspace"
            }
        }
    }

    static _DetectJetBrainsContext(ctx) {
        parsed := this.ParseJetBrainsTitle(ctx.title)
        if (parsed.filePath != "") {
            ctx.filePath := parsed.filePath
            ctx.language := this.LanguageFromPath(parsed.filePath)
        }
        if (parsed.workspacePath != "") {
            ctx.cwd := this._StripTrailingSlash(parsed.workspacePath)
            ctx.cwdSource := "editor-workspace"
        }
    }

    static _DetectExplorerContext(ctx) {
        try {
            shellApp := ComObject("Shell.Application")
            for win in shellApp.Windows {
                try {
                    if (win.HWND = ctx.hwnd) {
                        path := win.Document.Folder.Self.Path
                        if (path != "" && DirExist(path)) {
                            ctx.cwd := this._StripTrailingSlash(path)
                            ctx.cwdSource := "uia"
                        }
                        break
                    }
                }
            }
        } catch as e {
            Log.Warn("ContextDetect Explorer COM lookup failed", e.Message)
        }
    }

    static _FindDescendantShells(rootPid) {
        all := ProcInfo.ListAll()
        byParent := Map()
        for entry in all {
            if !byParent.Has(entry.ppid)
                byParent[entry.ppid] := []
            byParent[entry.ppid].Push(entry)
        }

        shells := []
        queue := [rootPid]
        visited := Map(rootPid, true)

        while (queue.Length > 0) {
            cur := queue.RemoveAt(1)
            if !byParent.Has(cur)
                continue
            for child in byParent[cur] {
                if visited.Has(child.pid)
                    continue
                visited[child.pid] := true
                if this.IsShellExe(child.exe)
                    shells.Push(child)
                else
                    queue.Push(child.pid)
            }
        }
        return shells
    }

    ; --------------------------------------------------------
    ; 3. PURE HELPERS (unit-tested)
    ; --------------------------------------------------------
    static LanguageFromPath(pathOrName) {
        if (pathOrName = "")
            return ""
        SplitPath(pathOrName, , , &ext)
        if (ext = "")
            return ""
        extLower := StrLower(ext)
        return this._LANG_BY_EXT.Has(extLower) ? this._LANG_BY_EXT[extLower] : ""
    }

    static ParseVsCodeTitle(title) {
        res := {filePath: "", workspace: ""}
        if (title = "")
            return res

        clean := RegExReplace(title, "i)\s+-\s+(Visual Studio Code(\s+-\s+Insiders)?|VSCodium|Cursor)\s*$", "")
        clean := RegExReplace(clean, "^[●•]\s+", "")
        clean := Trim(clean)
        if (clean = "")
            return res

        parts := StrSplit(clean, " - ")
        if (parts.Length >= 2) {
            ws := RegExReplace(Trim(parts[parts.Length]), "\s+\(Workspace\)$", "")
            res.workspace := ws
            res.filePath := Trim(parts[1])
        } else {
            if InStr(clean, ".") && !DirExist(clean)
                res.filePath := clean
            else
                res.workspace := RegExReplace(clean, "\s+\(Workspace\)$", "")
        }
        return res
    }

    static ParseJetBrainsTitle(title) {
        res := {workspace: "", workspacePath: "", filePath: ""}
        if (title = "")
            return res

        ; Check for [C:\path\to\project] bracketed path
        if RegExMatch(title, "\[([A-Za-z]:\\[^\[\]]+)\]", &m)
            res.workspacePath := this._StripTrailingSlash(Trim(m[1]))

        ; Split on en-dash (U+2013) or standard " - "
        sep := InStr(title, " – ") ? " – " : " - "
        parts := StrSplit(title, sep)
        if (parts.Length >= 2) {
            res.workspace := Trim(RegExReplace(parts[1], "\s*\[[^\]]+\]", ""))
            lastPart := Trim(parts[parts.Length])
            if InStr(lastPart, ".")
                res.filePath := lastPart
        } else {
            res.workspace := Trim(RegExReplace(title, "\s*\[[^\]]+\]", ""))
        }
        return res
    }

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
