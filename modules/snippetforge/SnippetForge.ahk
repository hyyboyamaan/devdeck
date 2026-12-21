#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SNIPPETFORGE MODULE - OVERLAY & AUTHORING (P5-04)
; ============================================================

#Include "SnippetParser.ahk"
#Include "SnippetSources.ahk"
#Include "Expander.ahk"

class SnippetAuthoring {
    static DefaultUserFile() {
        dir := A_AppData "\DevDeck\snippets"
        if !DirExist(dir)
            try DirCreate(dir)
        return dir "\user.code-snippets"
    }

    static SaveSnippet(filePath, name, prefix, body, scope := "", desc := "") {
        data := Map()
        if FileExist(filePath) {
            try {
                parsed := Json_Parse(FileRead(filePath, "UTF-8"))
                if (parsed is Map)
                    data := parsed
            } catch {
            }
        }
        entry := Map("prefix", prefix, "body", StrSplit(StrReplace(body, "`r`n", "`n"), "`n"))
        if (scope != "")
            entry["scope"] := scope
        if (desc != "")
            entry["description"] := desc
        data[name] := entry

        txt := JSON.stringify(data, 99, "  ")
        try FileDelete(filePath)
        FileAppend(txt "`n", filePath, "UTF-8")
        return true
    }

    static DeleteSnippet(filePath, name) {
        if !FileExist(filePath)
            return false
        try {
            parsed := Json_Parse(FileRead(filePath, "UTF-8"))
            if !(parsed is Map) || !parsed.Has(name)
                return false
            parsed.Delete(name)
            txt := JSON.stringify(parsed, 99, "  ")
            FileDelete(filePath)
            FileAppend(txt "`n", filePath, "UTF-8")
            return true
        } catch {
            return false
        }
    }

    static ImportFromVsCode(vsCodeDir := "", targetFile := "") {
        vDir := vsCodeDir != "" ? vsCodeDir : (A_AppData "\Code\User\snippets")
        tFile := targetFile != "" ? targetFile : this.DefaultUserFile()
        snips := SnippetSources.LoadFromDirs([{path: vDir, source: "vscode-user"}])
        count := 0
        for s in snips {
            this.SaveSnippet(tFile, s.name, s.prefixes.Length > 1 ? s.prefixes : s.prefix, s.body, s.scope, s.description)
            count++
        }
        return count
    }

    static FindPrefixCollisions(snippets) {
        byPrefix := SnippetSources.IndexByPrefix(snippets)
        collisions := Map()
        for p, arr in byPrefix {
            if (arr.Length > 1)
                collisions[p] := arr
        }
        return collisions
    }
}

class SnippetForgeModule extends Module {
    _customFile := ""

    __New() {
        this.name := "snippetforge"
        this.title := "SnippetForge"
        this.defaultHotkey := "^!s"
    }

    Init(cfg) {
        if (cfg is Map && cfg.Has("user_file"))
            this._customFile := cfg["user_file"]
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        snips := SnippetSources.LoadForContext(ctx)
        items := this.BuildItems(snips, ctx)
        Overlay.Show((q, c) => items, ctx, {placeholder: "Search snippets (" (ctx.language != "" ? ctx.language : "all") ")...", preview: true})
    }

    BuildItems(snips, ctx) {
        collisions := SnippetAuthoring.FindPrefixCollisions(snips)
        userFile := this._customFile != "" ? this._customFile : SnippetAuthoring.DefaultUserFile()

        items := [
            Item({
                id: "create-snippet",
                title: "+ Create Snippet from Selection / Clipboard...",
                subtitle: "Save reusable snippet to " userFile,
                tag: "new",
                actions: [{key: "Enter", label: "Create", run: (it, c) => this._PromptCreate(userFile, ctx)}]
            }),
            Item({
                id: "import-vscode",
                title: "Import Snippets from VS Code",
                subtitle: "Copy %APPDATA%\Code\User\snippets into DevDeck library",
                tag: "import",
                actions: [{key: "Enter", label: "Import", run: (it, c) => SnippetAuthoring.ImportFromVsCode("", userFile)}]
            })
        ]

        for idx, s in snips {
            hasCollision := false
            for p in s.prefixes {
                if collisions.Has(StrLower(String(p))) {
                    hasCollision := true
                    break
                }
            }
            tag := hasCollision ? "COLLISION" : (s.scope != "" ? s.scope : "global")
            sub := "Prefix: " s.prefix (s.description != "" ? " — " s.description : "") (hasCollision ? " [prefix collision]" : "")
            snipObj := s
            items.Push(Item({
                id: "snip:" idx ":" s.name,
                title: s.name " (" s.prefix ")",
                subtitle: sub,
                detail: s.body,
                tag: tag,
                data: snipObj,
                actions: [
                    {key: "Enter", label: "Expand", run: ((so) => (it, c) => this._ExpandItem(so, c))(snipObj)},
                    {key: "^d", label: "Delete", run: ((so) => (it, c) => SnippetAuthoring.DeleteSnippet(so.HasOwnProp("file") ? so.file : userFile, so.name))(snipObj)}
                ]
            }))
        }
        return items
    }

    _ExpandItem(snip, ctx) {
        vars := Map()
        if IsObject(ctx) {
            if (ctx.filePath != "") {
                SplitPath(ctx.filePath, &fn, &dir, , &stem)
                vars["TM_FILENAME"] := fn
                vars["TM_FILENAME_BASE"] := stem
                vars["TM_DIRECTORY"] := dir
            }
            if (ctx.projectRoot != "") {
                SplitPath(ctx.projectRoot, &wsName)
                vars["WORKSPACE_NAME"] := wsName
            }
        }
        parsed := SnippetParser.ParseBody(snip.body, vars)
        hwnd := IsObject(ctx) ? ctx.hwnd : WinExist("A")
        exe := IsObject(ctx) ? ctx.exe : ""
        if (hwnd)
            try WinActivate("ahk_id " hwnd)
        Sleep(40)
        SnippetExpander.ExpandAndStart(parsed, hwnd, exe)
    }

    _PromptCreate(userFile, ctx) {
        ibName := InputBox("Snippet Name:", "DevDeck SnippetForge")
        if (ibName.Result != "OK" || Trim(ibName.Value) = "")
            return
        ibPref := InputBox("Trigger Prefix:", "DevDeck SnippetForge")
        if (ibPref.Result != "OK" || Trim(ibPref.Value) = "")
            return
        body := A_Clipboard
        if (body = "")
            body := "$1"
        scope := IsObject(ctx) ? ctx.language : ""
        SnippetAuthoring.SaveSnippet(userFile, Trim(ibName.Value), Trim(ibPref.Value), body, scope)
    }
}
