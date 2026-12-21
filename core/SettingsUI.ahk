#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SETTINGS UI & SAFE GLOBAL CONFIG WRITER (P7-01)
; ============================================================

class SettingsUI {
    static _gui := ""
    static _controls := Map()

    static DefaultGlobalPath() {
        dir := A_AppData "\DevDeck"
        if !DirExist(dir)
            try DirCreate(dir)
        return dir "\config.json"
    }

    static SaveGlobalConfig(updates, configPath := "") {
        fp := configPath != "" ? configPath : this.DefaultGlobalPath()
        SplitPath(fp, , &dir)
        if (dir != "" && !DirExist(dir))
            DirCreate(dir)

        existing := Map()
        if FileExist(fp) {
            parsed := Config.ReadFile(fp)
            if (parsed is Map)
                existing := parsed
        }

        if (updates is Map) {
            for k, v in updates {
                if (k = "modules" && v is Map) {
                    if !existing.Has("modules") || !(existing["modules"] is Map)
                        existing["modules"] := Map()
                    for mName, mCfg in v {
                        if !existing["modules"].Has(mName) || !(existing["modules"][mName] is Map)
                            existing["modules"][mName] := Map()
                        if (mCfg is Map) {
                            for mk, mv in mCfg
                                existing["modules"][mName][mk] := mv
                        }
                    }
                } else {
                    existing[k] := v
                }
            }
        }

        txt := JSON.stringify(existing, 99, "  ")
        tmp := fp ".tmp." A_TickCount
        FileAppend(txt "`n", tmp, "UTF-8")
        FileMove(tmp, fp, true)
        return true
    }

    static Open(configPath := "") {
        this.Close()
        fp := configPath != "" ? configPath : this.DefaultGlobalPath()
        cfg := Config.Global()
        modsCfg := (cfg is Map && cfg.Has("modules") && cfg["modules"] is Map) ? cfg["modules"] : Map()

        g := Gui("+AlwaysOnTop", "DevDeck Settings")
        g.SetFont("s9", "Segoe UI")
        g.Add("Text", "xm ym w460 Bold", "Modules & Hotkeys")

        this._controls := Map()
        modList := Registry.ListModules()
        for idx, m in modList {
            mCfg := modsCfg.Has(m.name) && (modsCfg[m.name] is Map) ? modsCfg[m.name] : Map()
            isEnabled := mCfg.Has("enabled") ? !!mCfg["enabled"] : true
            hk := mCfg.Has("hotkey") ? String(mCfg["hotkey"]) : m.defaultHotkey

            chk := g.Add("CheckBox", "xm w170 " (isEnabled ? "Checked" : ""), m.title " (" m.name ")")
            edt := g.Add("Edit", "x+10 yp-3 w160", hk)
            this._controls[m.name] := {chk: chk, edt: edt}
        }

        g.Add("Text", "xm y+14 w120", "Preferred Shell:")
        curShell := (cfg is Map && cfg.Has("shell")) ? String(cfg["shell"]) : "pwsh"
        ddlShell := g.Add("DropDownList", "x+10 yp-3 w160 Choose1", ["pwsh", "powershell", "cmd", "bash"])
        try ddlShell.Text := curShell

        g.Add("Text", "xm y+10 w120", "Theme:")
        curTheme := (cfg is Map && cfg.Has("theme")) ? String(cfg["theme"]) : "auto"
        ddlTheme := g.Add("DropDownList", "x+10 yp-3 w160 Choose1", ["auto", "dark", "light"])
        try ddlTheme.Text := curTheme

        btnSave := g.Add("Button", "xm y+16 w100 Default", "Save")
        btnCancel := g.Add("Button", "x+10 yp w100", "Cancel")
        btnSave.OnEvent("Click", (*) => this._OnSave(fp, ddlShell, ddlTheme))
        btnCancel.OnEvent("Click", (*) => this.Close())
        g.OnEvent("Close", (*) => this.Close())
        g.OnEvent("Escape", (*) => this.Close())

        this._gui := g
        g.Show("AutoSize")
    }

    static _OnSave(fp, ddlShell, ddlTheme) {
        modUpdates := Map()
        for mName, ctrls in this._controls {
            modUpdates[mName] := Map(
                "enabled", ctrls.chk.Value ? true : false,
                "hotkey", Trim(ctrls.edt.Value)
            )
        }
        updates := Map(
            "modules", modUpdates,
            "shell", ddlShell.Text,
            "theme", ddlTheme.Text
        )
        this.SaveGlobalConfig(updates, fp)
        this.Close()
    }

    static Close() {
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
    }
}
