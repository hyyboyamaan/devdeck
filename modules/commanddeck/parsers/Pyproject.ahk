#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PYPROJECT.TOML & TOX.INI PARSER (Restricted TOML)
; ============================================================
; Supports [project.scripts], [tool.poetry.scripts],
; [tool.hatch.envs.<env>.scripts], [tool.pdm.scripts],
; [tool.pytest.ini_options], and optional tox.ini envlist.
; Detects runner (uv/poetry/pdm/hatch) from lockfiles/sections.
; ============================================================

class PyprojectParser extends Parser {
    Detect(root) {
        return root != "" && (FileExist(root "\pyproject.toml") != "" || FileExist(root "\tox.ini") != "")
    }

    static DetectRunner(root, tomlContent := "") {
        if FileExist(root "\uv.lock")
            return "uv run"
        if FileExist(root "\poetry.lock") || InStr(tomlContent, "[tool.poetry")
            return "poetry run"
        if FileExist(root "\pdm.lock") || InStr(tomlContent, "[tool.pdm")
            return "pdm run"
        if InStr(tomlContent, "[tool.hatch")
            return "hatch run"
        return ""
    }

    Parse(root) {
        cmds := []
        tomlPath := root "\pyproject.toml"
        if FileExist(tomlPath) {
            try {
                content := FileRead(tomlPath, "UTF-8")
                runner := PyprojectParser.DetectRunner(root, content)
                for c in PyprojectParser.ParseTomlContent(content, root, runner)
                    cmds.Push(c)
            } catch as e {
                Log.Warn("PyprojectParser failed", e.Message)
            }
        }

        toxPath := root "\tox.ini"
        if FileExist(toxPath) {
            try {
                toxContent := FileRead(toxPath, "UTF-8")
                for c in PyprojectParser.ParseToxContent(toxContent, root)
                    cmds.Push(c)
            } catch as e {
                Log.Warn("PyprojectParser tox.ini failed", e.Message)
            }
        }
        return cmds
    }

    static ParseTomlContent(content, root, runner := "") {
        cmds := []
        normalized := StrReplace(content, "`r`n", "`n")
        section := ""
        hasPytest := false

        for _, rawLine in StrSplit(normalized, "`n") {
            line := RegExReplace(rawLine, "\s+#.*$", "")
            trimmed := Trim(line)
            if (trimmed = "" || SubStr(trimmed, 1, 1) = "#")
                continue

            if RegExMatch(trimmed, "^\[([^\]]+)\]$", &sm) {
                section := Trim(sm[1])
                if (section = "tool.pytest.ini_options" && !hasPytest) {
                    hasPytest := true
                    prefix := runner != "" ? runner " " : ""
                    cmds.Push(Command({
                        source: "pyproject.toml",
                        name: "pytest",
                        command: prefix "pytest",
                        cwd: root,
                        description: "Run pytest test suite"
                    }))
                }
                continue
            }

            if !RegExMatch(trimmed, '^([A-Za-z0-9_.-]+)\s*=\s*(.+)$', &km)
                continue

            key := km[1]
            val := Trim(km[2], ' "`'')

            if (section = "project.scripts" || section = "tool.poetry.scripts") {
                prefix := (section = "tool.poetry.scripts") ? "poetry run " : (runner != "" ? runner " " : "")
                cmds.Push(Command({
                    source: "pyproject.toml",
                    name: key,
                    command: prefix key,
                    cwd: root,
                    description: val
                }))
            } else if (section = "tool.pdm.scripts") {
                cmds.Push(Command({
                    source: "pyproject.toml (pdm)",
                    name: key,
                    command: "pdm run " key,
                    cwd: root,
                    description: val
                }))
            } else if RegExMatch(section, "^tool\.hatch\.envs\.([^.]+)\.scripts$", &hm) {
                envName := hm[1]
                cmds.Push(Command({
                    source: "pyproject.toml (hatch)",
                    name: envName ":" key,
                    command: "hatch run " (envName = "default" ? "" : envName ":") key,
                    cwd: root,
                    description: val
                }))
            }
        }
        return cmds
    }

    static ParseToxContent(content, root) {
        cmds := []
        normalized := StrReplace(content, "`r`n", "`n")
        for _, line in StrSplit(normalized, "`n") {
            if RegExMatch(Trim(line), "^envlist\s*=\s*(.+)$", &em) {
                for _, envName in StrSplit(em[1], ",") {
                    e := Trim(envName)
                    if (e != "") {
                        cmds.Push(Command({
                            source: "tox.ini",
                            name: "tox -e " e,
                            command: "tox -e " e,
                            cwd: root,
                            description: "Run tox environment " e
                        }))
                    }
                }
            }
        }
        return cmds
    }
}
