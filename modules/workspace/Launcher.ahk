#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK WORKSPACE - LAUNCHER & PLACEMENT ENGINE (P4-06)
; ============================================================

class WorkspaceLauncher {
    static BuildWtCommand(stepOrPanes, defaultCwd := "") {
        ; Accepts either a single step object or an array of pane/tab specs:
        ; [{action: "new-tab"|"split-pane", orientation: "H"|"V", cwd, command, title}]
        panes := (stepOrPanes is Array) ? stepOrPanes : [stepOrPanes]
        parts := []
        for idx, p in panes {
            action := this._Get(p, "action", idx = 1 ? "new-tab" : "split-pane")
            orient := StrUpper(this._Get(p, "orientation", ""))
            cwd := this._Get(p, "cwd", defaultCwd)
            title := this._Get(p, "title", "")
            cmd := this._Get(p, "command", "")

            seg := action
            if (action = "split-pane" && (orient = "H" || orient = "V"))
                seg .= " -" orient
            if (cwd != "")
                seg .= ' -d "' cwd '"'
            if (title != "")
                seg .= ' --title "' StrReplace(title, '"', '\"') '"'
            if (cmd != "")
                seg .= " " cmd
            parts.Push(seg)
        }

        joined := ""
        for idx, seg in parts
            joined .= (idx > 1 ? " `; " : "") seg
        return "wt.exe " joined
    }

    static BuildBrowserCommand(urls, browserExe := "") {
        urlList := (urls is Array) ? urls : [urls]
        quoted := ""
        for idx, u in urlList {
            if (u != "")
                quoted .= (quoted != "" ? " " : "") '"' u '"'
        }
        if (browserExe != "")
            return '"' browserExe '" ' quoted
        return quoted
    }

    static BuildStepCommand(step, defaultCwd := "") {
        t := step.type
        cwd := step.cwd != "" ? step.cwd : defaultCwd
        switch t {
            case "terminal":
                if (step.HasOwnProp("panes") && step.panes is Array)
                    return this.BuildWtCommand(step.panes, cwd)
                return this.BuildWtCommand({action: "new-tab", cwd: cwd, command: step.command}, cwd)
            case "editor":
                target := step.path != "" ? step.path : cwd
                cmd := step.command != "" ? step.command : "code"
                return cmd (target != "" ? ' "' target '"' : "")
            case "browser", "url":
                urls := step.HasOwnProp("urls") ? step.urls : (step.url != "" ? step.url : step.path)
                exe := step.HasOwnProp("browser") ? step.browser : ""
                return this.BuildBrowserCommand(urls, exe)
            case "docker":
                return step.command
            default:
                return step.command
        }
    }

    static SnapshotWindows() {
        snap := Map()
        for hwnd in WinGetList() {
            snap[hwnd] := true
        }
        return snap
    }

    static MatchesCriteria(hwnd, criteria) {
        if !IsObject(criteria)
            return false
        try {
            if !DllCall("IsWindowVisible", "ptr", hwnd, "int")
                return false
            if (criteria.HasOwnProp("exe") && criteria.exe != "") {
                exe := WinGetProcessName("ahk_id " hwnd)
                if !InStr(StrLower(exe), StrLower(criteria.exe))
                    return false
            }
            if (criteria.HasOwnProp("class") && criteria.class != "") {
                cls := WinGetClass("ahk_id " hwnd)
                if (StrLower(cls) != StrLower(criteria.class))
                    return false
            }
            if (criteria.HasOwnProp("title") && criteria.title != "") {
                ttl := WinGetTitle("ahk_id " hwnd)
                if !InStr(StrLower(ttl), StrLower(criteria.title))
                    return false
            }
            return true
        } catch {
            return false
        }
    }

    static WaitForNewWindow(snapshot, criteria, timeoutMs := 10000) {
        deadline := A_TickCount + Max(100, Integer(timeoutMs))
        while (A_TickCount < deadline) {
            for hwnd in WinGetList() {
                if !snapshot.Has(hwnd) && this.MatchesCriteria(hwnd, criteria)
                    return hwnd
            }
            Sleep(50)
        }
        return 0
    }

    static PlaceWindow(hwnd, placeSpec) {
        if (!hwnd || !IsObject(placeSpec))
            return false
        monitors := Win.Monitors()
        mon := WorkspaceConfig.SelectMonitor(monitors, placeSpec.monitor)
        if !IsObject(mon)
            return false
        rect := WorkspaceConfig.ZoneToRect(mon.work, placeSpec.zone)

        ; Wait briefly for rect stability, then move and schedule one re-apply
        Sleep(300)
        Win.MoveTo(hwnd, rect)
        SetTimer(() => this._ReapplyMove(hwnd, rect), -500)
        return true
    }

    static _ReapplyMove(hwnd, rect) {
        try {
            if WinExist("ahk_id " hwnd)
                Win.MoveTo(hwnd, rect)
        } catch {
        }
    }

    static ExecuteSteps(steps, defaultCwd := "", dryRun := false) {
        results := []
        for idx, step in steps {
            res := {index: idx, type: step.type, status: "ok", reason: "", hwnd: 0, cmd: ""}
            try {
                if (step.delay > 0 && !dryRun)
                    Sleep(step.delay)

                cmd := this.BuildStepCommand(step, defaultCwd)
                res.cmd := cmd
                if (dryRun) {
                    results.Push(res)
                    continue
                }

                snap := IsObject(step.wait) ? this.SnapshotWindows() : Map()
                cwd := step.cwd != "" ? step.cwd : defaultCwd

                if ((step.type = "url" || step.type = "browser") && (!step.HasOwnProp("browser") || step.browser = "")) {
                    Run(step.url != "" ? step.url : step.path)
                } else {
                    Exec.Spawn(cmd, cwd != "" ? {cwd: cwd} : "")
                }

                if IsObject(step.wait) {
                    hwnd := this.WaitForNewWindow(snap, step.wait, step.wait.timeoutMs)
                    if (!hwnd) {
                        res.status := "warn"
                        res.reason := "Timed out waiting for window"
                    } else {
                        res.hwnd := hwnd
                        if IsObject(step.place)
                            this.PlaceWindow(hwnd, step.place)
                    }
                }
            } catch as e {
                res.status := "error"
                res.reason := e.Message
                Log.Error("Workspace step " idx " failed: " e.Message)
            }
            results.Push(res)
        }
        return results
    }

    static _Get(obj, key, defaultVal := "") {
        if (obj is Map)
            return obj.Has(key) ? obj[key] : defaultVal
        if IsObject(obj) && obj.HasOwnProp(key)
            return obj.%key%
        return defaultVal
    }
}
