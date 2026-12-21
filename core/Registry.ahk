#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK MODULE REGISTRY & TRAY
; ============================================================
;
; Manages module registration, config-driven hotkey binding,
; conflict detection, and the DevDeck system tray menu.
;
; Dependencies:
;   Config.ahk, Log.ahk, Overlay.ahk
;
; Public interface:
;   class Module { name, title, defaultHotkey, Init(cfg), Invoke(ctx) }
;   Registry.Register(moduleInstance)
;   Registry.StartAll(globalCfg?, bindHotkeys?, buildTray?)
;
; ============================================================

class Module {
    name := ""
    title := ""
    defaultHotkey := ""

    Init(cfg) {
    }

    Invoke(ctx) {
    }
}

class Registry {
    static _modules := []
    static _byName := Map()
    static _boundHotkeys := Map()
    static _notifiedConflicts := Map()
    static _conflicts := []
    static _inFlight := Map()

    ; --------------------------------------------------------
    ; 1. REGISTER - Register a module instance
    ; --------------------------------------------------------
    static Register(moduleInstance) {
        if !IsObject(moduleInstance) || !moduleInstance.HasOwnProp("name") || moduleInstance.name = ""
            throw Error("Registry.Register requires a module with a non-empty 'name'.")

        name := String(moduleInstance.name)
        if this._byName.Has(name) {
            for idx, m in this._modules {
                if (m.name = name) {
                    this._modules[idx] := moduleInstance
                    break
                }
            }
        } else {
            this._modules.Push(moduleInstance)
        }
        this._byName[name] := moduleInstance
    }

    static Clear() {
        this._UnbindAll()
        this._modules := []
        this._byName := Map()
        this._notifiedConflicts := Map()
        this._conflicts := []
    }

    static Get(name) {
        return this._byName.Has(name) ? this._byName[name] : ""
    }

    static List() {
        out := []
        for m in this._modules
            out.Push(m)
        return out
    }

    static Conflicts() {
        out := []
        for c in this._conflicts
            out.Push(c)
        return out
    }

    ; --------------------------------------------------------
    ; 2. RESOLVE BINDING - Pure config-driven binding logic
    ; --------------------------------------------------------
    static ResolveBinding(mod, modCfg) {
        enabled := true
        if (modCfg is Map && modCfg.Has("enabled"))
            enabled := !!modCfg["enabled"]

        if (!enabled)
            return {enabled: false, hotkey: ""}

        hk := mod.HasOwnProp("defaultHotkey") ? String(mod.defaultHotkey) : ""
        if (modCfg is Map && modCfg.Has("hotkey")) {
            val := modCfg["hotkey"]
            if (val = false || val = "" || val = 0)
                hk := ""
            else
                hk := String(val)
        }

        return {enabled: true, hotkey: hk}
    }

    ; --------------------------------------------------------
    ; 3. STARTALL - Init modules, bind hotkeys, build tray
    ; --------------------------------------------------------
    static StartAll(globalCfg := "", bindHotkeys := true, buildTray := true) {
        cfg := (globalCfg is Map) ? globalCfg : Config.Global()

        this._UnbindAll()
        this._conflicts := []

        for mod in this._modules {
            modCfg := (cfg.Has(mod.name) && cfg[mod.name] is Map)
                ? cfg[mod.name]
                : Map()

            binding := this.ResolveBinding(mod, modCfg)
            if (!binding.enabled) {
                Log.Debug("Module disabled by config: " mod.name)
                continue
            }

            try {
                mod.Init(modCfg)
            } catch as e {
                Log.Error("Module Init failed: " mod.name, e.Message)
            }

            if (bindHotkeys && binding.hotkey != "") {
                this._BindModuleHotkey(mod, binding.hotkey)
            }
        }

        if (buildTray)
            this.BuildTrayMenu(cfg)
    }

    static _BindModuleHotkey(mod, hk) {
        if this._boundHotkeys.Has(hk) {
            existing := this._boundHotkeys[hk]
            this._RecordConflict(mod.name, hk, "Already bound by module '" existing "'")
            return false
        }

        try {
            Hotkey(hk, ((m) => (*) => this.InvokeModule(m))(mod), "On")
            this._boundHotkeys[hk] := mod.name
            return true
        } catch as e {
            this._RecordConflict(mod.name, hk, e.Message)
            return false
        }
    }

    static _UnbindAll() {
        for hk, _ in this._boundHotkeys {
            try Hotkey(hk, "Off")
        }
        this._boundHotkeys := Map()
    }

    static _RecordConflict(modName, hk, reason) {
        this._conflicts.Push({module: modName, hotkey: hk, reason: reason})
        Log.Warn("Hotkey conflict for " modName " (" hk ")", reason)

        conflictKey := modName ":" hk
        if !this._notifiedConflicts.Has(conflictKey) {
            this._notifiedConflicts[conflictKey] := true
            try TrayTip("Hotkey '" hk "' for " modName " failed to register: " reason, "DevDeck Hotkey Conflict", 2)
        }
    }

    ; --------------------------------------------------------
    ; 4. TRAY MENU & MODULE INVOCATION
    ; --------------------------------------------------------
    static BuildTrayMenu(cfg := "") {
        showTray := (cfg is Map && cfg.Has("show_tray_icon")) ? !!cfg["show_tray_icon"] : true
        A_IconHidden := !showTray

        A_TrayMenu.Delete()

        hasModules := false
        for mod in this._modules {
            modCfg := (cfg is Map && cfg.Has(mod.name) && cfg[mod.name] is Map)
                ? cfg[mod.name]
                : Map()
            binding := this.ResolveBinding(mod, modCfg)
            if (!binding.enabled)
                continue

            label := (mod.HasOwnProp("title") && mod.title != "") ? mod.title : mod.name
            if (binding.hotkey != "")
                label .= "`t" binding.hotkey

            A_TrayMenu.Add(label, ((m) => (*) => this.InvokeModule(m))(mod))
            hasModules := true
        }

        if (hasModules)
            A_TrayMenu.Add()

        A_TrayMenu.Add("Open config", (*) => this._OpenConfig())
        A_TrayMenu.Add("Open log folder", (*) => this._OpenLogFolder())
        A_TrayMenu.Add()
        A_TrayMenu.Add("Reload", (*) => Reload())
        A_TrayMenu.Add("Exit", (*) => ExitApp())
    }

    static InvokeModule(mod, ctx := "") {
        if this._inFlight.Has(mod.name) && this._inFlight[mod.name]
            return false
        this._inFlight[mod.name] := true
        try {
            mod.Invoke(ctx)
            return true
        } catch as e {
            Log.Error("Module Invoke failed: " mod.name, e.Message)
            return false
        } finally {
            this._inFlight[mod.name] := false
        }
    }

    static _OpenConfig() {
        try {
            SplitPath(Config.GlobalPath, , &dir)
            if !DirExist(dir)
                DirCreate(dir)
            if !FileExist(Config.GlobalPath)
                FileAppend("{}`r`n", Config.GlobalPath, "UTF-8")
            Run('"' Config.GlobalPath '"')
        } catch as e {
            Log.Error("Failed to open config", e.Message)
        }
    }

    static _OpenLogFolder() {
        try {
            SplitPath(Log.LogFile, , &dir)
            if !DirExist(dir)
                DirCreate(dir)
            Run('"' dir '"')
        } catch as e {
            Log.Error("Failed to open log folder", e.Message)
        }
    }
}
