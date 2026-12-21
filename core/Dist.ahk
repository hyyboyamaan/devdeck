#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK DISTRIBUTION, PORTABLE MODE & AUTOSTART (P7-02)
; ============================================================

class Dist {
    static _RUN_KEY := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
    static _RUN_VAL := "DevDeck"

    static IsPortable(baseDir := "") {
        dir := baseDir != "" ? RTrim(baseDir, "\") : A_ScriptDir
        return FileExist(dir "\portable.flag") != "" || FileExist(dir "\config.json") != ""
    }

    static ResolveConfigPath(baseDir := "") {
        dir := baseDir != "" ? RTrim(baseDir, "\") : A_ScriptDir
        if this.IsPortable(dir)
            return dir "\config.json"
        return A_AppData "\DevDeck\config.json"
    }

    static AutostartCommand(targetExe := "", scriptPath := "") {
        exe := targetExe != "" ? targetExe : A_AhkPath
        if (A_IsCompiled && targetExe = "")
            return '"' A_ScriptFullPath '"'
        sp := scriptPath != "" ? scriptPath : (A_ScriptDir "\devdeck.ahk")
        return '"' exe '" "' sp '"'
    }

    static IsAutostartEnabled() {
        try {
            val := RegRead(this._RUN_KEY, this._RUN_VAL)
            return val != ""
        } catch {
            return false
        }
    }

    static SetAutostart(enabled, targetExe := "", scriptPath := "") {
        try {
            if (enabled) {
                cmd := this.AutostartCommand(targetExe, scriptPath)
                RegWrite(cmd, "REG_SZ", this._RUN_KEY, this._RUN_VAL)
            } else {
                try RegDelete(this._RUN_KEY, this._RUN_VAL)
            }
            return true
        } catch as e {
            Log.Error("Dist.SetAutostart failed: " e.Message)
            return false
        }
    }

    static CheckUpdate(currentVersion, cfg := "", repo := "hyyboyamaan/devdeck") {
        optIn := (cfg is Map && cfg.Has("check_updates")) ? !!cfg["check_updates"] : false
        if (!optIn)
            return {checked: false, optIn: false, available: false, latest: "", url: ""}

        try {
            req := ComObject("WinHttp.WinHttpRequest.5.1")
            req.SetTimeouts(3000, 3000, 3000, 3000)
            req.Open("GET", "https://api.github.com/repos/" repo "/releases/latest", false)
            req.SetRequestHeader("User-Agent", "DevDeck/" currentVersion)
            req.Send()
            if (req.Status = 200) {
                parsed := Json_Parse(req.ResponseText)
                if (parsed is Map && parsed.Has("tag_name")) {
                    tag := LTrim(String(parsed["tag_name"]), "v")
                    htmlUrl := parsed.Get("html_url", "")
                    return {
                        checked: true,
                        optIn: true,
                        available: (tag != "" && tag != LTrim(currentVersion, "v")),
                        latest: tag,
                        url: htmlUrl
                    }
                }
            }
        } catch {
        }
        return {checked: true, optIn: true, available: false, latest: "", url: ""}
    }
}
