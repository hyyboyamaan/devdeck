#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PACKAGE.JSON PARSER
; ============================================================
; Detects npm/pnpm/yarn/bun via lockfiles, preserves script
; declaration order, and expands monorepo workspaces.
; ============================================================

class PackageJsonParser extends Parser {
    Detect(root) {
        return root != "" && FileExist(root "\package.json") != ""
    }

    static DetectManager(root) {
        if FileExist(root "\pnpm-lock.yaml")
            return "pnpm"
        if FileExist(root "\yarn.lock")
            return "yarn"
        if (FileExist(root "\bun.lockb") || FileExist(root "\bun.lock"))
            return "bun"
        return "npm"
    }

    Parse(root) {
        pm := PackageJsonParser.DetectManager(root)
        cmds := this._ParsePackageFile(root, root "\package.json", pm, "package.json")

        ; Expand workspaces if present
        try {
            raw := FileRead(root "\package.json", "UTF-8")
            pkg := Json.Parse(raw)
            if (pkg is Map && pkg.Has("workspaces")) {
                patterns := []
                ws := pkg["workspaces"]
                if (ws is Array)
                    patterns := ws
                else if (ws is Map && ws.Has("packages") && ws["packages"] is Array)
                    patterns := ws["packages"]

                for pat in patterns {
                    for wsDir in this._ExpandWorkspacePattern(root, String(pat)) {
                        wsPkgPath := wsDir "\package.json"
                        if !FileExist(wsPkgPath)
                            continue
                        wsLabel := this._ReadPackageName(wsPkgPath, wsDir, root)
                        for c in this._ParsePackageFile(wsDir, wsPkgPath, pm, "package.json (" wsLabel ")")
                            cmds.Push(c)
                    }
                }
            }
        } catch as e {
            Log.Warn("PackageJsonParser workspace scan failed", e.Message)
        }

        return cmds
    }

    _ParsePackageFile(cwd, pkgPath, pm, sourceLabel) {
        cmds := []
        if !FileExist(pkgPath)
            return cmds

        try {
            raw := FileRead(pkgPath, "UTF-8")
            pkg := Json.Parse(raw)
        } catch as e {
            Log.Warn("PackageJsonParser failed to parse " pkgPath, e.Message)
            return cmds
        }

        if !(pkg is Map) || !pkg.Has("scripts") || !(pkg["scripts"] is Map)
            return cmds

        scripts := pkg["scripts"]
        orderedKeys := PackageJsonParser.ExtractScriptOrder(raw)
        seen := Map()

        for k in orderedKeys {
            if scripts.Has(k) && !seen.Has(k) {
                seen[k] := true
                cmds.Push(Command({
                    source: sourceLabel,
                    name: k,
                    command: pm " run " k,
                    cwd: cwd,
                    description: String(scripts[k])
                }))
            }
        }

        ; Fallback for any key missed by order extraction
        for k, v in scripts {
            if !seen.Has(k) {
                cmds.Push(Command({
                    source: sourceLabel,
                    name: k,
                    command: pm " run " k,
                    cwd: cwd,
                    description: String(v)
                }))
            }
        }

        return cmds
    }

    static ExtractScriptOrder(rawJson) {
        keys := []
        if !RegExMatch(rawJson, '"scripts"\s*:\s*\{', &m)
            return keys

        pos := m.Pos + m.Len
        depth := 1
        inStr := false
        escaped := false
        len := StrLen(rawJson)
        blockStart := pos
        blockEnd := len

        while (pos <= len && depth > 0) {
            ch := SubStr(rawJson, pos, 1)
            if (inStr) {
                if (escaped) {
                    escaped := false
                } else if (ch = "\") {
                    escaped := true
                } else if (ch = '"') {
                    inStr := false
                }
            } else {
                if (ch = '"') {
                    inStr := true
                } else if (ch = "{") {
                    depth += 1
                } else if (ch = "}") {
                    depth -= 1
                    if (depth = 0) {
                        blockEnd := pos - 1
                        break
                    }
                }
            }
            pos += 1
        }

        body := SubStr(rawJson, blockStart, blockEnd - blockStart + 1)
        p := 1
        while RegExMatch(body, '"((?:\\.|[^"\\])+)"\s*:', &km, p) {
            keys.Push(km[1])
            p := km.Pos + km.Len
        }
        return keys
    }

    _ExpandWorkspacePattern(root, pat) {
        dirs := []
        clean := StrReplace(Trim(pat), "/", "\")
        if (clean = "" || SubStr(clean, 1, 1) = "!")
            return dirs

        if (InStr(clean, "*")) {
            base := RegExReplace(clean, "\\\*.*$", "")
            searchRoot := base != "" ? (root "\" base) : root
            if DirExist(searchRoot) {
                Loop Files, searchRoot "\*", "D" {
                    dirs.Push(A_LoopFileFullPath)
                }
            }
        } else {
            full := root "\" clean
            if DirExist(full)
                dirs.Push(full)
        }
        return dirs
    }

    _ReadPackageName(pkgPath, wsDir, root) {
        try {
            pkg := Json.Parse(FileRead(pkgPath, "UTF-8"))
            if (pkg is Map && pkg.Has("name") && pkg["name"] != "")
                return String(pkg["name"])
        }
        return StrReplace(wsDir, root "\", "")
    }
}
