#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK MAKEFILE PARSER
; ============================================================

class MakefileParser extends Parser {
    Detect(root) {
        return root != "" && (FileExist(root "\Makefile") != "" || FileExist(root "\makefile") != "" || FileExist(root "\GNUmakefile") != "")
    }

    Parse(root) {
        path := ""
        for cand in ["Makefile", "makefile", "GNUmakefile"] {
            if FileExist(root "\" cand) {
                path := root "\" cand
                break
            }
        }
        if (path = "")
            return []

        try {
            content := FileRead(path, "UTF-8")
        } catch {
            return []
        }
        return MakefileParser.ParseContent(content, root)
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
                if RegExMatch(trimmed, "^##\s*(.+)$", &dm)
                    prevDoc := Trim(dm[1])
                else
                    prevDoc := ""
                continue
            }
            ; Skip recipe lines (tab-indented) and variable assignments / includes
            if (SubStr(line, 1, 1) = "`t" || SubStr(line, 1, 1) = " ") {
                prevDoc := ""
                continue
            }
            if RegExMatch(trimmed, "^(include|-include|sinclude|ifeq|ifneq|ifdef|ifndef|else|endif|export)\b") {
                prevDoc := ""
                continue
            }
            if RegExMatch(trimmed, "^[A-Za-z0-9_.-]+\s*[:+?]?=") {
                prevDoc := ""
                continue
            }

            ; Target line: target: [deps] [## doc]
            if RegExMatch(trimmed, "^([A-Za-z0-9_.-]+)\s*:([^=]|$)", &tm) {
                target := tm[1]
                if (SubStr(target, 1, 1) = "." || InStr(target, "%")) {
                    prevDoc := ""
                    continue
                }
                desc := prevDoc
                if RegExMatch(trimmed, "##\s*(.+)$", &idm)
                    desc := Trim(idm[1])

                if !seen.Has(target) {
                    seen[target] := true
                    cmds.Push(Command({
                        source: "Makefile",
                        name: target,
                        command: "make " target,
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
