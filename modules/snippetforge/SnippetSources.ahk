#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SNIPPETFORGE - SOURCES & LANGUAGE SCOPE (P5-02)
; ============================================================

class SnippetSources {
    static DefaultDirs(projectRoot := "") {
        dirs := []
        ddDir := A_AppData "\DevDeck\snippets"
        dirs.Push({path: ddDir, source: "devdeck"})
        vscDir := A_AppData "\Code\User\snippets"
        dirs.Push({path: vscDir, source: "vscode-user"})
        if (projectRoot != "")
            dirs.Push({path: RTrim(projectRoot, "\") "\.vscode", source: "workspace"})
        return dirs
    }

    static LoadFromDirs(dirSpecs) {
        all := []
        for ds in dirSpecs {
            dir := (ds is Map) ? ds["path"] : ds.path
            srcName := (ds is Map) ? ds["source"] : ds.source
            if (dir = "" || !DirExist(dir))
                continue

            ; *.code-snippets
            loop files dir "\*.code-snippets", "F" {
                snips := SnippetParser.ParseFile(A_LoopFileFullPath, "")
                for s in snips {
                    s.source := srcName
                    s.file := A_LoopFileFullPath
                    all.Push(s)
                }
            }

            ; *.json (except workspace .vscode where settings.json/tasks.json live)
            if (srcName != "workspace") {
                loop files dir "\*.json", "F" {
                    SplitPath(A_LoopFileFullPath, , , , &stem)
                    defScope := (StrLower(stem) = "global") ? "" : StrLower(stem)
                    snips := SnippetParser.ParseFile(A_LoopFileFullPath, defScope)
                    for s in snips {
                        s.source := srcName
                        s.file := A_LoopFileFullPath
                        all.Push(s)
                    }
                }
            }
        }
        return all
    }

    static LoadForContext(ctx := "", extraDirs := "") {
        proj := IsObject(ctx) ? ctx.projectRoot : ""
        lang := IsObject(ctx) ? ctx.language : ""
        dirs := this.DefaultDirs(proj)
        if (extraDirs is Array) {
            for ed in extraDirs
                dirs.Push(ed)
        }
        all := this.LoadFromDirs(dirs)
        return this.FilterByLanguage(all, lang)
    }

    static MatchesLanguage(snippet, language) {
        lang := StrLower(Trim(String(language)))
        sc := StrLower(Trim(String(snippet.scope)))
        if (sc = "" || lang = "")
            return true
        for part in StrSplit(sc, ",") {
            if (Trim(part) = lang)
                return true
        }
        return false
    }

    static FilterByLanguage(snippets, language) {
        out := []
        for s in snippets {
            if this.MatchesLanguage(s, language)
                out.Push(s)
        }
        return out
    }

    static IndexByPrefix(snippets) {
        idx := Map()
        for s in snippets {
            for p in s.prefixes {
                k := StrLower(String(p))
                if !idx.Has(k)
                    idx[k] := []
                idx[k].Push(s)
            }
        }
        return idx
    }
}
