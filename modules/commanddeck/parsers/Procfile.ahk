#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PROCFILE PARSER
; ============================================================

class ProcfileParser extends Parser {
    Detect(root) {
        return root != "" && FileExist(root "\Procfile") != ""
    }

    Parse(root) {
        path := root "\Procfile"
        if !FileExist(path)
            return []
        try {
            content := FileRead(path, "UTF-8")
        } catch {
            return []
        }
        return ProcfileParser.ParseContent(content, root)
    }

    static ParseContent(content, root) {
        cmds := []
        normalized := StrReplace(content, "`r`n", "`n")
        for _, line in StrSplit(normalized, "`n") {
            trimmed := Trim(line)
            if (trimmed = "" || SubStr(trimmed, 1, 1) = "#")
                continue
            if RegExMatch(trimmed, "^([A-Za-z0-9_-]+)\s*:\s*(.+)$", &pm) {
                cmds.Push(Command({
                    source: "Procfile",
                    name: pm[1],
                    command: Trim(pm[2]),
                    cwd: root,
                    description: "Procfile process: " pm[1]
                }))
            }
        }
        return cmds
    }
}
