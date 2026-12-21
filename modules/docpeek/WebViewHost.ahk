#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK DOCPEEK - WEBVIEW2 HOST & FALLBACK PREVIEW (P6-02)
; ============================================================

class WebViewHost {
    static _RUNTIME_GUID := "{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
    static _INSTALL_URL := "https://developer.microsoft.com/en-us/microsoft-edge/webview2/"

    static CheckRuntime() {
        ver := ""
        for root in [
            "HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\" this._RUNTIME_GUID,
            "HKLM\SOFTWARE\Microsoft\EdgeUpdate\Clients\" this._RUNTIME_GUID,
            "HKCU\Software\Microsoft\EdgeUpdate\Clients\" this._RUNTIME_GUID
        ] {
            try {
                v := RegRead(root, "pv")
                if (v != "" && v != "0.0.0.0") {
                    ver := v
                    break
                }
            } catch {
            }
        }
        loaderExists := FileExist(A_ScriptDir "\..\lib\WebView2.ahk") != "" || FileExist(A_ScriptDir "\lib\WebView2.ahk") != ""
        return {
            runtimeInstalled: ver != "",
            version: ver,
            loaderAvailable: loaderExists,
            available: (ver != "" && loaderExists),
            installUrl: this._INSTALL_URL,
            message: ver = ""
                ? "Microsoft Edge WebView2 Runtime is not installed. Using plain-text fallback. Install from: " this._INSTALL_URL
                : (loaderExists ? "WebView2 ready (" ver ")" : "WebView2 runtime (" ver ") detected; plain-text fallback active (lib/WebView2.ahk not bundled).")
        }
    }

    static SanitizeHtml(html) {
        s := String(html)
        ; Remove <script> blocks
        s := RegExReplace(s, "is)<script\b[^>]*>.*?</script>", "")
        ; Remove inline event handlers (onclick=, onload=, etc.)
        s := RegExReplace(s, "i)\s+on[a-z]+\s*=\s*([`'`"]).*?\1", "")
        ; Neutralize javascript: URLs
        s := RegExReplace(s, "i)javascript\s*:", "about:blank#")
        return s
    }

    static ShouldOpenExternally(url, allowRemote := false) {
        u := StrLower(Trim(String(url)))
        if (u = "" || SubStr(u, 1, 6) = "about:" || SubStr(u, 1, 5) = "data:")
            return false
        if (SubStr(u, 1, 7) = "http://" || SubStr(u, 1, 8) = "https://")
            return !allowRemote
        return true
    }

    static BuildThemedDocument(html, isDark := true) {
        clean := this.SanitizeHtml(html)
        bg := isDark ? "#1e1e1e" : "#ffffff"
        fg := isDark ? "#d4d4d4" : "#222222"
        codeBg := isDark ? "#2d2d2d" : "#f3f3f3"
        linkCol := isDark ? "#4fc1ff" : "#0066cc"

        css := "body{font-family:Segoe UI,sans-serif;background:" bg ";color:" fg ";margin:16px;line-height:1.5;}"
            . "a{color:" linkCol ";}"
            . "pre,code{font-family:Consolas,monospace;background:" codeBg ";padding:2px 5px;border-radius:4px;}"
            . "pre{padding:10px;overflow-x:auto;}"

        return "<!DOCTYPE html><html><head><meta charset='utf-8'><style>" css "</style></head><body>" clean "</body></html>"
    }

    static HtmlToPlainText(html) {
        s := this.SanitizeHtml(html)
        s := RegExReplace(s, "i)<(br|p|div|h[1-6]|li|tr)[^>]*>", "`r`n")
        s := RegExReplace(s, "<[^>]+>", "")
        s := StrReplace(s, "&lt;", "<")
        s := StrReplace(s, "&gt;", ">")
        s := StrReplace(s, "&amp;", "&")
        s := StrReplace(s, "&quot;", '"')
        s := StrReplace(s, "&#39;", "'")
        s := StrReplace(s, "&nbsp;", " ")
        s := RegExReplace(s, "(`r`n){3,}", "`r`n`r`n")
        return Trim(s, " `t`r`n")
    }
}

class DocPeekViewer {
    _gui := ""
    _lv := ""
    _edtPreview := ""
    _lblBanner := ""
    _results := []
    _allowRemote := false

    Open(results, title := "DevDeck DocPeek", allowRemote := false) {
        this.Close()
        this._results := results
        this._allowRemote := allowRemote
        rt := WebViewHost.CheckRuntime()

        g := Gui("+Resize +MinSize700x450", title)
        g.SetFont("s9", "Segoe UI")
        this._lblBanner := g.Add("Text", "xm w860 " (rt.available ? "cGreen" : "cGray"), rt.message)
        this._lv := g.Add("ListView", "xm w300 h420 -Multi", ["Title", "Source"])
        this._lv.ModifyCol(1, 210)
        this._lv.ModifyCol(2, 80)

        g.SetFont("s9", "Consolas")
        this._edtPreview := g.Add("Edit", "x+10 yp w550 h420 ReadOnly Multi VScroll")

        for idx, r in results
            this._lv.Add("", r.title, r.source)

        this._lv.OnEvent("ItemFocus", (ctrl, row) => this._ShowRow(row))
        this._lv.OnEvent("DoubleClick", (ctrl, row) => this._OpenExternal(row))
        g.OnEvent("Close", (*) => this.Close())
        g.OnEvent("Escape", (*) => this.Close())

        this._gui := g
        g.Show("w880 h470")
        if (results.Length > 0)
            this._ShowRow(1)
    }

    _ShowRow(row) {
        if (row < 1 || row > this._results.Length)
            return
        r := this._results[row]
        DocSources.RecordVisit(r.url != "" ? r.url : r.localPath)
        txt := r.title "`r`nSource: " r.source "`r`n" (r.url != "" ? "URL: " r.url : "File: " r.localPath) "`r`n`r`n"
            . WebViewHost.HtmlToPlainText(r.snippet)
        this._edtPreview.Value := txt
    }

    _OpenExternal(row) {
        if (row < 1 || row > this._results.Length)
            return
        r := this._results[row]
        target := r.url != "" ? r.url : r.localPath
        if (target != "" && WebViewHost.ShouldOpenExternally(target, this._allowRemote))
            try Run(target)
    }

    Close() {
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
    }
}
