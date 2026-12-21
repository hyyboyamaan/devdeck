#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK JUSTFILE PARSER
; ============================================================

class JustfileParser extends Parser {
    Detect(root) {
        return root != "" && (FileExist(root "\justfile") != "" || FileExist(root "\Justfile") != "")
    }

    Parse(root) {
        path := FileExist(root "\justfile") ? (root "\justfile") : (FileExist(root "\Justfile") ? (root "\Justfile") : "")
        if (path = "")
            return []
        try {
            content := FileRead(path, "UTF-8")
        } catch {
            return []
        }
        return JustfileParser.ParseContent(content, root)
    }

    static ParseContent(content, root) {
        cmds := []
        seen := Map()
        normalized := StrReplace(content, "`r`n", "`n")
        prevDoc := ""

        for _, line in StrSplit(normalized, "`n") {
            trimmed := Trim(line)
            if (trimmed = "") {
                prevDoc := ""
                continue
            }
            if (SubStr(trimmed, 1, 1) = "#") {
                if !RegExMatch(trimmed, "^#!") {
                    prevDoc := Trim(SubStr(trimmed, 2))
                }
                continue
            }
            if (SubStr(line, 1, 1) = " " || SubStr(line, 1, 1) = "`t") {
                prevDoc := ""
                continue
            }
            if RegExMatch(trimmed, "^(set|alias|export|import|mod)\b") || RegExMatch(trimmed, "^[A-Za-z0-9_-]+\s*:=") {
                prevDoc := ""
                continue
            }

            ; Recipe: [@]name [params...]: [deps...]
            if RegExMatch(trimmed, "^@?([A-Za-z_][A-Za-z0-9_-]*)([^:]*):", &rm) {
                name := rm[1]
                params := Trim(rm[2])
                if !seen.Has(name) {
                    seen[name] := true
                    desc := prevDoc
                    if (params != "")
                        desc := (desc != "" ? desc " " : "") "(params: " params ")"
                    cmds.Push(Command({
                        source: "justfile",
                        name: name,
                        command: "just " name,
                        cwd: root,
                        description: desc
                    }))
                }
            }
            prevDoc := ""
        }
        return cmds
    }
}
