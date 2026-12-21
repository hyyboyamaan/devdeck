#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK OVERLAY SHELL MODULE
; ============================================================
;
; Shared hotkey-summoned UI shell: borderless always-on-top GUI
; with Edit + ListView, debounced fuzzy filtering, keyboard nav,
; footer hint line, optional preview pane, Ctrl+K action menu,
; focus restore, monitor-aware DPI centering, dark/light mode.
;
; Dependencies:
;   Config.ahk, Log.ahk, Fuzzy.ahk
;
; Public interface:
;   class Item { id, title, subtitle, detail, tag, data, actions }
;   Overlay.Show(provider, ctx?, opts?)
;   Overlay.Hide()
;
; ============================================================

class Item {
    id := ""
    title := ""
    subtitle := ""
    detail := ""
    tag := ""
    data := ""
    actions := []

    __New(props := "") {
        if !IsObject(props)
            return
        if (props is Map) {
            for k in ["id", "title", "subtitle", "detail", "tag", "data", "actions"] {
                if props.Has(k)
                    this.%k% := props[k]
            }
        } else {
            for k in ["id", "title", "subtitle", "detail", "tag", "data", "actions"] {
                if props.HasOwnProp(k)
                    this.%k% := props.%k%
            }
        }
    }
}

class Overlay {
    static DEFAULT_MAX_ROWS := 200
    static DEFAULT_DEBOUNCE_MS := 30

    static _gui := 0
    static _edit := 0
    static _lv := 0
    static _preview := 0
    static _status := 0
    static _footer := 0

    static _provider := ""
    static _ctx := ""
    static _opts := ""
    static _prevHwnd := 0
    static _allItems := []
    static _visibleItems := []
    static _selectedIndex := 0
    static _maxRows := 200
    static _debounceMs := 30
    static _isPreview := false
    static _keyHandler := ""
    static _debounceTimer := ""
    static _isOpen := false

    ; --------------------------------------------------------
    ; 1. SHOW - Open or refresh overlay
    ; --------------------------------------------------------
    static Show(provider, ctx := "", opts := "") {
        if (!this._isOpen) {
            this._prevHwnd := DllCall("GetForegroundWindow", "ptr")
        }

        this._provider := provider
        this._ctx := ctx
        this._opts := opts
        this._maxRows := this._GetOpt(opts, "maxRows", this.DEFAULT_MAX_ROWS)
        this._debounceMs := this._GetOpt(opts, "debounceMs", this.DEFAULT_DEBOUNCE_MS)
        this._isPreview := this._GetOpt(opts, "preview", false)

        this._DestroyGui()
        this._BuildGui()
        this._ApplyFilter("")

        this._isOpen := true
        this._gui.Show()
        this._edit.Focus()
    }

    ; --------------------------------------------------------
    ; 2. HIDE - Close overlay and restore previous focus
    ; --------------------------------------------------------
    static Hide() {
        if (!this._isOpen && !this._gui)
            return

        this._CancelDebounce()
        this._isOpen := false

        onClose := this._GetOpt(this._opts, "onClose", "")
        prevHwnd := this._prevHwnd
        this._prevHwnd := 0

        this._DestroyGui()

        if (prevHwnd && DllCall("IsWindow", "ptr", prevHwnd, "int")) {
            try WinActivate("ahk_id " prevHwnd)
        }

        if (onClose != "" && (onClose is Func || onClose is Closure)) {
            try onClose.Call()
        }
    }

    ; --------------------------------------------------------
    ; 3. PURE HELPERS (unit-tested headlessly)
    ; --------------------------------------------------------
    static FilterItems(query, items, maxRows := 200) {
        if !(items is Array)
            return {visible: [], total: 0, truncated: 0}

        matched := Fuzzy.Filter(
            query,
            items,
            (it) => {
                title: (IsObject(it) && it.HasOwnProp("title")) ? it.title : String(it),
                subtitle: (IsObject(it) && it.HasOwnProp("subtitle")) ? it.subtitle : ""
            }
        )

        total := matched.Length
        if (maxRows > 0 && total > maxRows) {
            visible := []
            loop maxRows
                visible.Push(matched[A_Index])
            return {visible: visible, total: total, truncated: total - maxRows}
        }

        return {visible: matched, total: total, truncated: 0}
    }

    static NextIndex(curIdx, delta, count) {
        if (count <= 0)
            return 0
        if (curIdx <= 0)
            curIdx := 1
        nxt := curIdx + delta
        if (nxt < 1)
            return 1
        if (nxt > count)
            return count
        return nxt
    }

    static FormatFooter(item) {
        base := "Enter: Run   Ctrl+K: Actions   Esc: Close"
        if !IsObject(item) || !item.HasOwnProp("actions") || !(item.actions is Array) || item.actions.Length = 0
            return base

        parts := []
        for idx, act in item.actions {
            if !IsObject(act)
                continue
            label := act.HasOwnProp("label") ? act.label : ""
            key := act.HasOwnProp("key") ? act.key : ""
            if (idx = 1 && label != "") {
                parts.Push("Enter: " label)
            } else if (key != "" && label != "") {
                parts.Push(key ": " label)
            }
        }
        parts.Push("Ctrl+K: Actions")
        parts.Push("Esc: Close")

        out := ""
        for i, p in parts
            out .= (i > 1 ? "   " : "") p
        return out
    }

    static CenterRect(workRect, winW, winH) {
        w := Min(winW, workRect.right - workRect.left)
        h := Min(winH, workRect.bottom - workRect.top)
        x := workRect.left + ((workRect.right - workRect.left - w) // 2)
        y := workRect.top + ((workRect.bottom - workRect.top - h) // 2)
        return {x: x, y: y, w: w, h: h}
    }

    ; --------------------------------------------------------
    ; 4. GUI CONSTRUCTION & THEME
    ; --------------------------------------------------------
    static _BuildGui() {
        mon := this._GetMonitorMetrics(this._prevHwnd)
        scale := mon.dpi / 96.0

        baseW := this._isPreview ? 960 : 720
        baseH := 460
        winW := Round(baseW * scale)
        winH := Round(baseH * scale)
        rect := this.CenterRect(mon.work, winW, winH)

        dark := this._IsDarkMode()
        bgColor := dark ? "1E1E1E" : "F5F5F5"
        ctrlBg := dark ? "252526" : "FFFFFF"
        fgColor := dark ? "E6E6E6" : "1E1E1E"
        dimColor := dark ? "A0A0A0" : "555555"

        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", "DevDeck")
        g.BackColor := bgColor
        g.MarginX := Round(12 * scale)
        g.MarginY := Round(10 * scale)

        fontSize := Max(9, Round(10 * scale))
        g.SetFont("s" fontSize " c" fgColor, "Segoe UI")

        pad := Round(12 * scale)
        innerW := rect.w - (pad * 2)
        editH := Round(32 * scale)
        footerH := Round(22 * scale)
        statusH := Round(18 * scale)
        bodyY := pad + editH + Round(8 * scale)
        bodyH := rect.h - bodyY - statusH - footerH - Round(18 * scale)

        placeholder := this._GetOpt(this._opts, "placeholder", "Type to filter...")
        edit := g.Add("Edit", "x" pad " y" pad " w" innerW " h" editH " Background" ctrlBg " c" fgColor)
        try DllCall("SendMessageW", "ptr", edit.Hwnd, "uint", 0x1501, "ptr", true, "wstr", placeholder) ; EM_SETCUEBANNER

        lvW := this._isPreview ? Round(innerW * 0.58) : innerW
        multiOpt := this._GetOpt(this._opts, "multiSelect", false) ? "" : " -Multi"
        lv := g.Add("ListView", "x" pad " y" bodyY " w" lvW " h" bodyH " -Hdr +Report" multiOpt " Background" ctrlBg " c" fgColor, ["Title", "Subtitle", "Tag"])
        lv.ModifyCol(1, Round(lvW * 0.48))
        lv.ModifyCol(2, Round(lvW * 0.36))
        lv.ModifyCol(3, Round(lvW * 0.14))

        previewCtrl := 0
        if (this._isPreview) {
            pvX := pad + lvW + Round(8 * scale)
            pvW := innerW - lvW - Round(8 * scale)
            previewCtrl := g.Add("Edit", "x" pvX " y" bodyY " w" pvW " h" bodyH " ReadOnly Multi -WantReturn Background" ctrlBg " c" fgColor)
        }

        statusY := bodyY + bodyH + Round(4 * scale)
        footerY := statusY + statusH + Round(2 * scale)
        g.SetFont("s" Max(8, Round(9 * scale)) " c" dimColor, "Segoe UI")
        statusCtrl := g.Add("Text", "x" pad " y" statusY " w" innerW " h" statusH, "")
        footerCtrl := g.Add("Text", "x" pad " y" footerY " w" innerW " h" footerH, "Enter: Run   Ctrl+K: Actions   Esc: Close")

        ; Best-effort dark mode window frame & ListView theme
        if (dark) {
            try {
                useDark := 1
                DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "int", 20, "int*", &useDark, "int", 4)
                DllCall("uxtheme\SetWindowTheme", "ptr", lv.Hwnd, "wstr", "DarkMode_Explorer", "ptr", 0)
            }
        }

        edit.OnEvent("Change", (*) => this._OnQueryChange())
        lv.OnEvent("ItemFocus", (ctrl, row) => this._OnRowSelected(row))
        lv.OnEvent("DoubleClick", (ctrl, row) => this._RunDefaultAction(row))
        g.OnEvent("Escape", (*) => this.Hide())

        this._keyHandler := (wParam, lParam, msg, hwnd) => this._OnKeyDown(wParam, lParam, msg, hwnd)
        OnMessage(0x0100, this._keyHandler)

        ; Position off-screen? No, Move before Show.
        g.Show("Hide x" rect.x " y" rect.y " w" rect.w " h" rect.h)

        this._gui := g
        this._edit := edit
        this._lv := lv
        this._preview := previewCtrl
        this._status := statusCtrl
        this._footer := footerCtrl
    }

    static _DestroyGui() {
        if (this._keyHandler != "") {
            try OnMessage(0x0100, this._keyHandler, 0)
            this._keyHandler := ""
        }
        if (this._gui) {
            try this._gui.Destroy()
            this._gui := 0
        }
        this._edit := 0
        this._lv := 0
        this._preview := 0
        this._status := 0
        this._footer := 0
    }

    ; --------------------------------------------------------
    ; 5. FILTERING & LISTVIEW RENDERING
    ; --------------------------------------------------------
    static _OnQueryChange() {
        this._CancelDebounce()
        fn := (*) => this._ApplyFilter(this._edit ? this._edit.Value : "")
        this._debounceTimer := fn
        SetTimer(fn, -this._debounceMs)
    }

    static _CancelDebounce() {
        if (this._debounceTimer != "") {
            try SetTimer(this._debounceTimer, 0)
            this._debounceTimer := ""
        }
    }

    static _ApplyFilter(query) {
        if (!this._gui || !this._lv)
            return

        try {
            if (this._provider is Array) {
                rawItems := this._provider
            } else if (this._provider is Func || this._provider is Closure) {
                rawItems := this._provider.Call(query, this._ctx)
            } else {
                rawItems := []
            }
        } catch as e {
            Log.Error("Overlay provider failed", e.Message)
            rawItems := []
        }

        res := this.FilterItems(query, rawItems, this._maxRows)
        this._visibleItems := res.visible

        this._lv.Opt("-Redraw")
        this._lv.Delete()
        for it in this._visibleItems {
            title := (IsObject(it) && it.HasOwnProp("title")) ? String(it.title) : String(it)
            subtitle := (IsObject(it) && it.HasOwnProp("subtitle")) ? String(it.subtitle) : ""
            tag := (IsObject(it) && it.HasOwnProp("tag")) ? String(it.tag) : ""
            this._lv.Add(, title, subtitle, tag)
        }
        this._lv.Opt("+Redraw")

        if (this._visibleItems.Length > 0) {
            this._lv.Modify(1, "Select Focus")
            this._OnRowSelected(1)
        } else {
            this._selectedIndex := 0
            if (this._preview)
                this._preview.Value := ""
            if (this._footer)
                this._footer.Value := this.FormatFooter("")
        }

        if (this._status) {
            this._status.Value := res.truncated > 0
                ? res.visible.Length " of " res.total " (+" res.truncated " more)"
                : res.total " items"
        }
    }

    static _OnRowSelected(row) {
        if (row < 1 || row > this._visibleItems.Length) {
            this._selectedIndex := 0
            return
        }
        this._selectedIndex := row
        it := this._visibleItems[row]
        if (this._preview)
            this._preview.Value := (IsObject(it) && it.HasOwnProp("detail")) ? String(it.detail) : ""
        if (this._footer)
            this._footer.Value := this.FormatFooter(it)
    }

    ; --------------------------------------------------------
    ; 6. KEYBOARD & ACTIONS
    ; --------------------------------------------------------
    static _OnKeyDown(wParam, lParam, msg, hwnd) {
        if (!this._gui || !this._isOpen)
            return

        if (hwnd != this._edit.Hwnd && hwnd != this._lv.Hwnd) {
            if !DllCall("IsChild", "ptr", this._gui.Hwnd, "ptr", hwnd, "int")
                return
        }

        count := this._visibleItems.Length
        cur := this._selectedIndex > 0 ? this._selectedIndex : 1

        switch wParam {
            case 0x1B: ; Esc
                this.Hide()
                return 0
            case 0x0D: ; Enter
                this._RunDefaultAction(cur)
                return 0
            case 0x26: ; Up
                this._SelectRow(this.NextIndex(cur, -1, count))
                return 0
            case 0x28: ; Down
                this._SelectRow(this.NextIndex(cur, 1, count))
                return 0
            case 0x21: ; PgUp
                this._SelectRow(this.NextIndex(cur, -10, count))
                return 0
            case 0x22: ; PgDn
                this._SelectRow(this.NextIndex(cur, 10, count))
                return 0
            case 0x24: ; Home (when Ctrl or in ListView)
                if (hwnd = this._lv.Hwnd || GetKeyState("Ctrl", "P")) {
                    this._SelectRow(this.NextIndex(1, 0, count))
                    return 0
                }
            case 0x23: ; End (when Ctrl or in ListView)
                if (hwnd = this._lv.Hwnd || GetKeyState("Ctrl", "P")) {
                    this._SelectRow(this.NextIndex(count, 0, count))
                    return 0
                }
            case 0x4B: ; Ctrl+K
                if GetKeyState("Ctrl", "P") {
                    this._ShowActionMenu(cur)
                    return 0
                }
        }
    }

    static _SelectRow(row) {
        if (row < 1 || row > this._visibleItems.Length || !this._lv)
            return
        this._lv.Modify(0, "-Select")
        this._lv.Modify(row, "Select Focus Vis")
        this._OnRowSelected(row)
    }

    static _RunDefaultAction(row) {
        if (row < 1 || row > this._visibleItems.Length)
            return
        it := this._visibleItems[row]
        if !IsObject(it) || !it.HasOwnProp("actions") || !(it.actions is Array) || it.actions.Length = 0
            return
        this._ExecuteAction(it.actions[1], it)
    }

    static _ShowActionMenu(row) {
        if (row < 1 || row > this._visibleItems.Length)
            return
        it := this._visibleItems[row]
        if !IsObject(it) || !it.HasOwnProp("actions") || !(it.actions is Array) || it.actions.Length = 0
            return

        m := Menu()
        for act in it.actions {
            if !IsObject(act)
                continue
            label := act.HasOwnProp("label") ? act.label : "Action"
            key := act.HasOwnProp("key") ? act.key : ""
            text := key != "" ? "[" key "] " label : label
            boundAct := act
            m.Add(text, ((a, item) => (*) => this._ExecuteAction(a, item))(boundAct, it))
        }
        m.Show()
    }

    static _ExecuteAction(act, it) {
        if !IsObject(act) || !act.HasOwnProp("run")
            return
        runFn := act.run
        if !(runFn is Func || runFn is Closure)
            return
        this.Hide()
        try {
            runFn.Call(it, this._ctx)
        } catch as e {
            Log.Error("Overlay action failed", e.Message)
        }
    }

    ; --------------------------------------------------------
    ; 7. MONITOR, DPI & THEME HELPERS
    ; --------------------------------------------------------
    static _GetMonitorMetrics(hwnd) {
        hMon := DllCall("MonitorFromWindow", "ptr", hwnd ? hwnd : 0, "uint", 2, "ptr")
        mi := Buffer(40, 0)
        NumPut("uint", 40, mi, 0)
        work := {left: 0, top: 0, right: A_ScreenWidth, bottom: A_ScreenHeight}
        if (hMon && DllCall("GetMonitorInfoW", "ptr", hMon, "ptr", mi.Ptr, "int")) {
            work := {
                left: NumGet(mi, 20, "int"),
                top: NumGet(mi, 24, "int"),
                right: NumGet(mi, 28, "int"),
                bottom: NumGet(mi, 32, "int")
            }
        }

        dpiX := 96
        dpiY := 96
        try {
            if (hMon) {
                DllCall("shcore\GetDpiForMonitor", "ptr", hMon, "int", 0, "uint*", &dpiX, "uint*", &dpiY, "int")
            }
        }
        if (dpiX <= 0)
            dpiX := 96

        return {work: work, dpi: dpiX}
    }

    static _IsDarkMode() {
        try {
            cfg := Config.Global()
            if (cfg.Has("theme")) {
                if (cfg["theme"] = "dark")
                    return true
                if (cfg["theme"] = "light")
                    return false
            }
        }
        try {
            val := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme")
            return (val = 0)
        }
        return true
    }

    static _GetOpt(opts, key, defaultVal) {
        if !IsObject(opts)
            return defaultVal
        if (opts is Map)
            return opts.Has(key) ? opts[key] : defaultVal
        return opts.HasOwnProp(key) ? opts.%key% : defaultVal
    }
}
