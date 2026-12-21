#Requires AutoHotkey v2.0

; Assumes Json.ahk and Log.ahk are already included (single entry point includes everything).

; Config: defaults < global (%APPDATA%\DevDeck\config.json) < project (<root>\.devdeck.json).
class Config {
    static GlobalPath := A_AppData "\DevDeck\config.json"

    static Defaults() {
        return Map(
            "theme", "system",
            "show_tray_icon", true,
            "run_elevated", false,
        )
    }

    static Global() {
        merged := this.DeepCopy(this.Defaults())
        this.Merge(merged, this.ReadFile(this.GlobalPath))
        return merged
    }

    static ForProject(projectRoot) {
        merged := this.Global()
        path := RTrim(projectRoot, "\/") "\.devdeck.json"
        this.Merge(merged, this.ReadFile(path))
        return merged
    }

    static Module(name, projectRoot := "") {
        merged := this.Global()
        if projectRoot != "" {
            path := RTrim(projectRoot, "\/") "\.devdeck.json"
            this.Merge(merged, this.ReadFile(path))
        }
        ; module config lives under a top-level key matching the module name
        mod := merged.Has(name) && merged[name] is Map ? merged[name] : Map()
        return mod
    }

    static ReadFile(path) {
        if !FileExist(path)
            return Map()
        try {
            text := FileRead(path, "UTF-8")
            result := Json_Parse(text)
            if result is Map
                return result
            Log.Error("Config root is not an object: " path)
            return Map()
        } catch as e {
            Log.Error("Invalid JSON in " path ": " e.Message)
            return Map()
        }
    }

    static Merge(target, source) {
        for k, v in source {
            if v is Map && target.Has(k) && target[k] is Map
                this.Merge(target[k], v)
            else
                target[k] := v
        }
    }

    static DeepCopy(obj) {
        if obj is Map {
            copy := Map()
            for k, v in obj
                copy[k] := this.DeepCopy(v)
            return copy
        }
        if obj is Array {
            copy := []
            for v in obj
                copy.Push(this.DeepCopy(v))
            return copy
        }
        return obj
    }
}
