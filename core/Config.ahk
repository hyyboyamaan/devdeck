
#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CONFIGURATION MODULE
; ============================================================
;
; Configuration precedence (lowest to highest):
;
;   1. Defaults
;   2. Global:  %APPDATA%\DevDeck\config.json
;   3. Project: <projectRoot>\.devdeck.json
;
; Features:
;   - Recursive Map merging
;   - Array replacement
;   - Safe JSON loading
;   - Independent configuration instances
;   - Minimal unnecessary allocations
;   - Centralized project-path resolution
;
; Dependencies:
;   Json.ahk
;   Log.ahk
;
; ============================================================

class Config {

    static GlobalPath := A_AppData "\DevDeck\config.json"


    ; --------------------------------------------------------
    ; 1. DEFAULT CONFIGURATION
    ; --------------------------------------------------------

    static Defaults() {
        ; Returns a fresh Map on every invocation.
        ; Therefore, no DeepCopy() is necessary.

        return Map(
            "theme", "system",
            "show_tray_icon", true,
            "run_elevated", false
        )
    }


    ; --------------------------------------------------------
    ; 2. GLOBAL CONFIGURATION
    ; --------------------------------------------------------

    static Global() {
        config := this.Defaults()

        this.Merge(
            config,
            this.ReadFile(this.GlobalPath)
        )

        return config
    }


    ; --------------------------------------------------------
    ; 3. PROJECT CONFIGURATION
    ; --------------------------------------------------------

    static ForProject(projectRoot) {
        config := this.Global()

        if (projectRoot = "")
            return config

        projectPath := this.ProjectPath(projectRoot)

        this.Merge(
            config,
            this.ReadFile(projectPath)
        )

        return config
    }


    ; --------------------------------------------------------
    ; 4. MODULE CONFIGURATION
    ; --------------------------------------------------------

    static Module(name, projectRoot := "") {
        ; Reuse the existing configuration pipeline.

        config := projectRoot = ""
            ? this.Global()
            : this.ForProject(projectRoot)

        ; Return the requested module configuration.

        if (config.Has(name) && config[name] is Map)
            return config[name]

        return Map()
    }


    ; --------------------------------------------------------
    ; 5. PROJECT PATH RESOLUTION
    ; --------------------------------------------------------

    static ProjectPath(projectRoot) {
        return RTrim(projectRoot, "\/") "\.devdeck.json"
    }


    ; --------------------------------------------------------
    ; 6. JSON FILE LOADING
    ; --------------------------------------------------------

    static ReadFile(path) {

        if !FileExist(path)
            return Map()

        try {
            content := FileRead(path, "UTF-8")

            result := Json_Parse(content)

            if (result is Map)
                return result

            Log.Error(
                "Config root is not an object: " path
            )

        } catch as e {
            Log.Error(
                "Invalid JSON in " path ": " e.Message
            )
        }

        return Map()
    }


    ; --------------------------------------------------------
    ; 7. RECURSIVE CONFIGURATION MERGING
    ; --------------------------------------------------------

    static Merge(target, source) {

        for key, value in source {

            ; Recursively merge nested objects when both
            ; the existing and incoming values are Maps.

            if (
                value is Map
                && target.Has(key)
                && target[key] is Map
            ) {
                this.Merge(target[key], value)
            }
            else {
                ; Replace scalar values, arrays, or values
                ; whose existing types do not match.

                target[key] := value
            }
        }

        return target
    }


    ; --------------------------------------------------------
    ; 8. DEEP COPY UTILITY
    ; --------------------------------------------------------
    ; Retained for compatibility with potential existing
    ; callers. Not needed by the configuration pipeline.

    static DeepCopy(obj) {

        if (obj is Map) {
            copy := Map()

            for key, value in obj
                copy[key] := this.DeepCopy(value)

            return copy
        }

        if (obj is Array) {
            copy := []

            for value in obj
                copy.Push(this.DeepCopy(value))

            return copy
        }

        return obj
    }
}
