#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK DOCPEEK MODULE (P6-03)
; ============================================================

#Include "DocSources.ahk"
#Include "WebViewHost.ahk"

class DocPeekModule extends Module {
    static _lastSourceByLang := Map()
    _viewer := ""

    __New() {
        this.name := "docpeek"
        this.title := "DocPeek"
        this.defaultHotkey := "^!d"
        this._viewer := DocPeekViewer()
    }

    Init(cfg) {
    }

    static RememberSource(lang, source) {
        if (lang != "" && source != "")
            this._lastSourceByLang[StrLower(lang)] := source
    }

    static LastSourceForLanguage(lang) {
        k := StrLower(String(lang))
        return this._lastSourceByLang.Has(k) ? this._lastSourceByLang[k] : ""
    }

    static ExtractFirstCodeBlock(snippet) {
        s := String(snippet)
        if RegExMatch(s, "is)\x60{3}[a-z0-9_-]*\R(.*?)\R\x60{3}", &m)
            return Trim(m[1], "`r`n")
        if RegExMatch(s, "is)<pre[^>]*>(.*?)</pre>", &m)
            return WebViewHost.HtmlToPlainText(m[1])
        if RegExMatch(s, "is)<code[^>]*>(.*?)</code>", &m)
            return WebViewHost.HtmlToPlainText(m[1])
        return ""
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        query := this._CaptureSelectionOrPrompt()
        if (query = "")
            return

        results := DocSources.Search(query, ctx)
        if (results.Length = 0) {
            Overlay.Show((q, c) => [Item({id: "no-docs", title: "No documentation found for '" query "'", subtitle: "Cache DevDocs or check project docs/", tag: "docs"})], ctx)
            return
        }

        items := this.BuildItems(results, ctx)
        Overlay.Show((q, c) => items, ctx, {placeholder: "DocPeek: " query "...", preview: true})
    }

    BuildItems(results, ctx) {
        items := []
        prefSource := IsObject(ctx) ? DocPeekModule.LastSourceForLanguage(ctx.language) : ""

        for idx, r in results {
            target := r.url != "" ? r.url : r.localPath
            code := DocPeekModule.ExtractFirstCodeBlock(r.snippet)
            plain := WebViewHost.HtmlToPlainText(r.snippet)
            rObj := r
            tStr := target
            cStr := code != "" ? code : plain

            items.Push(Item({
                id: "doc:" idx ":" r.title,
                title: r.title,
                subtitle: (r.source = prefSource ? "[preferred] " : "") target,
                detail: plain,
                tag: r.source,
                data: rObj,
                actions: [
                    {key: "Enter", label: "Open in Browser/File", run: ((ro, ts) => (it, c) => this._OpenTarget(ro, ts, c))(rObj, tStr)},
                    {key: "^o", label: "Split Preview", run: ((rs) => (it, c) => this._viewer.Open(rs))(results)},
                    {key: "^u", label: "Copy URL", run: ((ts) => (it, c) => (A_Clipboard := ts))(tStr)},
                    {key: "^b", label: "Copy Code Block", run: ((cs) => (it, c) => (A_Clipboard := cs))(cStr)},
                    {key: "^i", label: "Insert Snippet", run: ((cs, cx) => (it, c) => this._InsertIntoPrev(cs, cx))(cStr, ctx)}
                ]
            }))
        }
        return items
    }

    _OpenTarget(r, target, ctx) {
        if IsObject(ctx)
            DocPeekModule.RememberSource(ctx.language, r.source)
        DocSources.RecordVisit(target)
        if (target != "")
            try Run(target)
    }

    _InsertIntoPrev(text, ctx) {
        if (text = "")
            return
        if IsObject(ctx) && ctx.hwnd
            try WinActivate("ahk_id " ctx.hwnd)
        Sleep(40)
        saved := ClipboardAll()
        try {
            A_Clipboard := text
            if ClipWait(1)
                SendInput("^v")
            Sleep(40)
        } finally {
            A_Clipboard := saved
        }
    }

    _CaptureSelectionOrPrompt() {
        saved := ClipboardAll()
        sel := ""
        try {
            A_Clipboard := ""
            SendInput("^c")
            if ClipWait(0.25)
                sel := Trim(A_Clipboard, " `t`r`n")
        } finally {
            A_Clipboard := saved
        }
        if (sel != "" && StrLen(sel) <= 120 && !InStr(sel, "`n"))
            return sel
        ib := InputBox("Search documentation:", "DevDeck DocPeek")
        return (ib.Result = "OK") ? Trim(ib.Value) : ""
    }
}
