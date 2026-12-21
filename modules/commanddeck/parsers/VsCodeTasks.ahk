#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK .VSCODE/TASKS.JSON PARSER (JSONC)
; ============================================================

class VsCodeTasksParser extends Parser {
    Detect(root) {
        return root != "" && FileExist(root "\.vscode\tasks.json") != ""
    }

    Parse(root) {
        path := root "\.vscode\tasks.json"
        if !FileExist(path)
            return []
        try {
            raw := FileRead(path, "UTF-8")
            return VsCodeTasksParser.ParseContent(raw, root)
        } catch as e {
            Log.Warn("VsCodeTasksParser failed", e.Message)
            return []
        }
    }

    static ParseContent(rawJsonc, root) {
        cmds := []
        doc := Json.Parse(rawJsonc)
        if !(doc is Map) || !doc.Has("tasks") || !(doc["tasks"] is Array)
            return cmds

        for t in doc["tasks"] {
            if !(t is Map) || !t.Has("label")
                continue

            label := String(t["label"])
            cmd := t.Has("command") ? String(t["command"]) : ""
            if (cmd = "")
                continue

            if (t.Has("args") && t["args"] is Array) {
                for arg in t["args"]
                    cmd .= " " VsCodeTasksParser.SubstituteVars(String(arg), root)
            }
            cmd := VsCodeTasksParser.SubstituteVars(cmd, root)

            cwd := root
            if (t.Has("options") && t["options"] is Map && t["options"].Has("cwd"))
                cwd := VsCodeTasksParser.SubstituteVars(String(t["options"]["cwd"]), root)

            cmds.Push(Command({
                source: ".vscode/tasks.json",
                name: label,
                command: cmd,
                cwd: cwd,
                description: t.Has("detail") ? String(t["detail"]) : "VS Code task"
            }))
        }
        return cmds
    }

    static SubstituteVars(text, root) {
        out := StrReplace(text, "${workspaceFolder}", root)
        SplitPath(root, &wsBase)
        out := StrReplace(out, "${workspaceFolderBasename}", wsBase)
        return out
    }
}
