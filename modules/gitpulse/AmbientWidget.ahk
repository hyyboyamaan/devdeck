#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK GITPULSE - AMBIENT WIDGET
; ============================================================

class AmbientWidget {
    static _gui := 0
    static _label := 0
    static _hook := 0
    static _hookCb := 0
    static _enabled := true
    static _position := "top-right"
    static _clickThrough := true
    static _debounceTimer := ""

    static Start(cfg := "") {
        if (cfg is Map) {
            if cfg.Has("ambient_enabled")
                this._enabled := !!cfg["ambient_enabled"]
            if cfg.Has("ambient_position")
                this._position := String(cfg["ambient_position"])
            if cfg.Has("ambient_click_through")
                this._clickThrough := !!cfg["ambient_click_through"]
        }
        if (!this._enabled)
            return

        this._EnsureGui()
        if (!this._hook) {
            this._hookCb := CallbackCreate((hHook, ev, hwnd, idObj, idChild, dwEvThread, dwms) => this._OnForegroundChange(), "Fast", 7)
            this._hook := DllCall("SetWinEventHook", "uint", 0x0003, "uint", 0x0003, "ptr", 0, "ptr", this._hookCb, "uint", 0, "uint", 0, "uint", 0, "ptr")
        }
        this.Refresh()
    }

    static Stop() {
        if (this._debounceTimer != "") {
            try SetTimer(this._debounceTimer, 0)
            this._debounceTimer := ""
        }
        if (this._hook) {
            try DllCall("UnhookWinEvent", "ptr", this._hook)
            this._hook := 0
        }
        if (this._hookCb) {
            try CallbackFree(this._hookCb)
            this._hookCb := 0
        }
        if (this._gui) {
            try this._gui.Destroy()
            this._gui := 0
            this._label := 0
        }
    }

    static _OnForegroundChange() {
        if (this._debounceTimer != "")
            try SetTimer(this._debounceTimer, 0)
        fn := (*) => this.Refresh()
        this._debounceTimer := fn
        SetTimer(fn, -150)
    }

    static Refresh() {
        if (!this._enabled)
            return
        ctx := ContextDetect.Capture()
        if (ctx.hwnd && this._gui && ctx.hwnd = this._gui.Hwnd)
            return

        dir := ctx.projectRoot != "" ? ctx.projectRoot : ctx.cwd
        repoRoot := dir != "" ? GitService.RepoRoot(dir) : ""
        if (repoRoot = "") {
            if (this._gui)
                this._gui.Hide()
            return
        }

        st := GitService.Status(repoRoot)
        if (!st.ok) {
            if (this._gui)
                this._gui.Hide()
            return
        }

        text := this.FormatBadge(repoRoot, st)
        this._EnsureGui()
        this._label.Value := text
        mon := Win.MonitorForWindow(ctx.hwnd)
        work := IsObject(mon) ? mon.work : {left: 0, top: 0, right: A_ScreenWidth, bottom: A_ScreenHeight}
        scale := IsObject(mon) ? mon.scale : 1.0
        w := Round(Max(180, StrLen(text) * 8 + 24) * scale)
        h := Round(28 * scale)
        rect := this.ComputeCornerRect(work, this._position, w, h, Round(14 * scale))
        this._gui.Show("NoActivate x" rect.x " y" rect.y " w" rect.w " h" rect.h)
    }

    static _EnsureGui() {
        if (this._gui)
            return
        ex := this._clickThrough ? " +E0x20" : ""
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale" ex, "DevDeck GitPulse")
        g.BackColor := "1E1E1E"
        g.SetFont("s9 cE6E6E6", "Segoe UI")
        this._label := g.Add("Text", "x10 y5 w400 h20", "")
        this._gui := g
    }

    ; --------------------------------------------------------
    ; PURE HELPERS (unit-tested)
    ; --------------------------------------------------------
    static FormatBadge(repoRoot, st) {
        SplitPath(RTrim(repoRoot, "\"), &repoName)
        dirty := st.staged + st.unstaged + st.untracked
        dirtyStr := dirty > 0 ? ("*" dirty) : "clean"
        ab := ""
        if (st.ahead > 0)
            ab .= " ↑" st.ahead
        if (st.behind > 0)
            ab .= " ↓" st.behind
        return repoName "  " st.branch "  " dirtyStr ab
    }

    static ComputeCornerRect(workRect, posName, winW, winH, margin := 14) {
        switch StrLower(posName) {
            case "top-left":
                return {x: workRect.left + margin, y: workRect.top + margin, w: winW, h: winH}
            case "bottom-left":
                return {x: workRect.left + margin, y: workRect.bottom - winH - margin, w: winW, h: winH}
            case "bottom-right":
                return {x: workRect.right - winW - margin, y: workRect.bottom - winH - margin, w: winW, h: winH}
            default: ; top-right
                return {x: workRect.right - winW - margin, y: workRect.top + margin, w: winW, h: winH}
        }
    }
}
