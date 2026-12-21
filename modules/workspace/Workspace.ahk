#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK WORKSPACE - SESSION CAPTURE & PERSISTENCE (P4-07)
; ============================================================

#Include "WorkspaceConfig.ahk"
#Include "Launcher.ahk"

class WorkspaceSession {
    static _launchedHwnds := []
    static _historyPath := ""

    static HistoryPath() {
        if (this._historyPath != "")
            return this._historyPath
        dir := EnvGet("LOCALAPPDATA") "\DevDeck"
        if !DirExist(dir)
            try DirCreate(dir)
        return dir "\workspace_history.json"
    }

    static RectToZonePct(rect, workRect) {
        ww := Max(1, workRect.right - workRect.left)
        wh := Max(1, workRect.bottom - workRect.top)
        rx := Round(((rect.x - workRect.left) * 100.0) / ww)
        ry := Round(((rect.y - workRect.top) * 100.0) / wh)
        rw := Max(5, Min(100, Round((rect.w * 100.0) / ww)))
        rh := Max(5, Min(100, Round((rect.h * 100.0) / wh)))
        return Map("x", Max(0, rx), "y", Max(0, ry), "w", rw, "h", rh)
    }

    static CaptureVisibleWindows(filterFn := "") {
        captured := []
        monitors := Win.Monitors()
        for hwnd in WinGetList() {
            try {
                if !DllCall("IsWindowVisible", "ptr", hwnd, "int")
                    continue
                ttl := WinGetTitle("ahk_id " hwnd)
                if (ttl = "")
                    continue
                exe := WinGetProcessName("ahk_id " hwnd)
                cls := WinGetClass("ahk_id " hwnd)
                if (cls = "Progman" || cls = "Shell_TrayWnd" || cls = "Windows.UI.Core.CoreWindow")
                    continue
                WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " hwnd)
                if (ww < 100 || wh < 80)
                    continue

                mon := Win.MonitorForWindow(hwnd)
                monIdx := IsObject(mon) ? mon.index : 1
                work := IsObject(mon) ? mon.work : {left: 0, top: 0, right: A_ScreenWidth, bottom: A_ScreenHeight}
                pct := this.RectToZonePct({x: wx, y: wy, w: ww, h: wh}, work)

                entry := {hwnd: hwnd, exe: exe, class: cls, title: ttl, monitor: monIdx, rectPct: pct}
                if (filterFn != "" && !filterFn.Call(entry))
                    continue
                captured.Push(entry)
            } catch {
                continue
            }
        }
        return captured
    }

    static BuildStepsFromCapture(captured, cwd := "") {
        steps := []
        for entry in captured {
            exeLow := StrLower(entry.exe)
            step := Map()
            if InStr(exeLow, "windowsterminal") || InStr(exeLow, "pwsh") || InStr(exeLow, "powershell") || InStr(exeLow, "cmd.exe") {
                step["type"] := "terminal"
                step["command"] := ""
            } else if InStr(exeLow, "code.exe") {
                step["type"] := "editor"
                step["path"] := cwd != "" ? cwd : "."
            } else {
                step["type"] := "run"
                step["command"] := entry.exe
            }
            if (cwd != "")
                step["cwd"] := cwd
            step["wait"] := Map("exe", entry.exe, "class", entry.class, "timeoutMs", 8000)
            step["place"] := Map("monitor", entry.monitor, "zone", entry.rectPct)
            steps.Push(step)
        }
        return steps
    }

    static SaveToDevDeckJson(projectRoot, steps, profileName := "default") {
        if (projectRoot = "" || !DirExist(projectRoot))
            return false
        filePath := RTrim(projectRoot, "\") "\.devdeck.json"
        existing := Map()
        if FileExist(filePath) {
            parsed := Config.ReadFile(filePath)
            if (parsed is Map)
                existing := parsed
        }
        if !existing.Has("workspace") || !(existing["workspace"] is Map)
            existing["workspace"] := Map()
        ws := existing["workspace"]
        if (profileName = "default")
            ws["steps"] := steps
        if !ws.Has("profiles") || !(ws["profiles"] is Map)
            ws["profiles"] := Map()
        ws["profiles"][profileName] := Map("steps", steps)

        txt := JSON.stringify(existing, 99, "  ")
        try FileDelete(filePath)
        FileAppend(txt "`n", filePath, "UTF-8")
        return true
    }

    static TrackLaunched(hwnd) {
        if (hwnd)
            this._launchedHwnds.Push(hwnd)
    }

    static CloseLaunched() {
        closed := 0
        for hwnd in this._launchedHwnds {
            try {
                if WinExist("ahk_id " hwnd) {
                    WinClose("ahk_id " hwnd)
                    closed++
                }
            } catch {
            }
        }
        this._launchedHwnds := []
        return closed
    }

    static RecordRecent(projectRoot, profileName := "default", historyPath := "") {
        hp := historyPath != "" ? historyPath : this.HistoryPath()
        list := this.GetRecent(hp)
        norm := RTrim(StrReplace(projectRoot, "/", "\"), "\")
        filtered := [Map("root", norm, "profile", profileName, "ts", A_Now)]
        for item in list {
            if !(item is Map)
                continue
            if (StrLower(item.Get("root", "")) = StrLower(norm) && item.Get("profile", "default") = profileName)
                continue
            filtered.Push(item)
            if (filtered.Length >= 15)
                break
        }
        txt := JSON.stringify(filtered, 99, "  ")
        try FileDelete(hp)
        FileAppend(txt "`n", hp, "UTF-8")
        return filtered
    }

    static GetRecent(historyPath := "") {
        hp := historyPath != "" ? historyPath : this.HistoryPath()
        if !FileExist(hp)
            return []
        try {
            raw := FileRead(hp, "UTF-8")
            parsed := Json_Parse(raw)
            return (parsed is Array) ? parsed : []
        } catch {
            return []
        }
    }
}

class WorkspaceModule extends Module {
    __New() {
        this.name := "workspace"
        this.title := "Workspace"
        this.defaultHotkey := "^!w"
    }

    Init(cfg) {
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        root := ctx.projectRoot != "" ? ctx.projectRoot : ctx.cwd
        items := []
        if (root != "") {
            ws := WorkspaceConfig.LoadFromProject(root)
            if (ws.ok && ws.steps.Length > 0) {
                items.Push(Item({
                    id: "ws-launch",
                    title: "Launch Workspace (" ws.steps.Length " steps)",
                    subtitle: root "\.devdeck.json",
                    tag: "workspace",
                    actions: [{key: "Enter", label: "Launch", run: (it, c) => this._Launch(root, ws.steps)}]
                }))
            }
            items.Push(Item({
                id: "ws-capture",
                title: "Capture Current Layout to .devdeck.json",
                subtitle: "Snapshot visible windows into " root "\.devdeck.json",
                tag: "capture",
                actions: [{key: "Enter", label: "Capture", run: (it, c) => this._Capture(root)}]
            }))
        }

        items.Push(Item({
            id: "ws-close",
            title: "Close Launched Workspace Windows (" WorkspaceSession._launchedHwnds.Length ")",
            subtitle: "Gracefully close windows opened by DevDeck Workspace",
            tag: "close",
            actions: [{key: "Enter", label: "Close", run: (it, c) => WorkspaceSession.CloseLaunched()}]
        }))

        for r in WorkspaceSession.GetRecent() {
            if !(r is Map)
                continue
            rRoot := r.Get("root", "")
            if (rRoot = "")
                continue
            items.Push(Item({
                id: "recent:" rRoot,
                title: "Recent: " rRoot,
                subtitle: "Profile: " r.Get("profile", "default"),
                tag: "recent",
                actions: [{key: "Enter", label: "Launch", run: ((rr) => (it, c) => this._LaunchProject(rr))(rRoot)}]
            }))
        }

        Overlay.Show((q, c) => items, ctx, {placeholder: "Workspace actions & recent..."})
    }

    _LaunchProject(root) {
        ws := WorkspaceConfig.LoadFromProject(root)
        if (ws.ok && ws.steps.Length > 0)
            this._Launch(root, ws.steps)
    }

    _Launch(root, steps) {
        WorkspaceSession.RecordRecent(root)
        results := WorkspaceLauncher.ExecuteSteps(steps, root, false)
        for r in results {
            if (r.hwnd)
                WorkspaceSession.TrackLaunched(r.hwnd)
        }
    }

    _Capture(root) {
        captured := WorkspaceSession.CaptureVisibleWindows()
        steps := WorkspaceSession.BuildStepsFromCapture(captured, root)
        WorkspaceSession.SaveToDevDeckJson(root, steps)
    }
}
