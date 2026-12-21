#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK DOCPEEK - DOCS SOURCES & OFFLINE CACHE (P6-01)
; ============================================================

class DocSources {
    static _cacheDir := ""
    static _recent := Map()

    static CacheDir() {
        if (this._cacheDir != "")
            return this._cacheDir
        dir := EnvGet("LOCALAPPDATA") "\DevDeck\docpeek"
        if !DirExist(dir)
            try DirCreate(dir)
        return dir
    }

    static SlugsForLanguage(lang) {
        l := StrLower(Trim(String(lang)))
        switch l {
            case "javascript": return ["javascript", "dom"]
            case "typescript": return ["typescript", "javascript", "dom"]
            case "python": return ["python~3.12"]
            case "rust": return ["rust"]
            case "go": return ["go"]
            case "html": return ["html", "css"]
            case "css": return ["css", "html"]
            default: return l != "" ? [l] : ["javascript", "python~3.12"]
        }
    }

    static RecordVisit(id) {
        this._recent[id] := A_TickCount
    }

    static Search(query, ctx := "", opts := "") {
        q := Trim(String(query))
        if (q = "")
            return []

        offline := IsObject(opts) && opts.HasOwnProp("offline") ? !!opts.offline : false
        cacheDir := IsObject(opts) && opts.HasOwnProp("cacheDir") ? opts.cacheDir : this.CacheDir()
        lang := IsObject(ctx) ? ctx.language : ""
        projRoot := IsObject(ctx) ? ctx.projectRoot : ""

        results := []
        ; 1. Local project docs (highest priority for repo-specific docs)
        if (projRoot != "") {
            for item in this.SearchProjectDocs(q, projRoot)
                results.Push(item)
        }

        ; 2. DevDocs (cached offline, or fetch on demand if !offline)
        for slug in this.SlugsForLanguage(lang) {
            for item in this.SearchDevDocs(q, slug, cacheDir, offline)
                results.Push(item)
        }

        ; 3. MDN (live only when !offline and web language)
        if (!offline && (lang = "" || lang = "javascript" || lang = "typescript" || lang = "html" || lang = "css")) {
            for item in this.SearchMdn(q)
                results.Push(item)
        }

        ; Sort descending by rank
        i := 2
        while (i <= results.Length) {
            cur := results[i]
            j := i - 1
            while (j >= 1 && results[j].rank < cur.rank) {
                results[j + 1] := results[j]
                j--
            }
            results[j + 1] := cur
            i++
        }
        return results
    }

    static SearchProjectDocs(query, projectRoot) {
        out := []
        if (projectRoot = "" || !DirExist(projectRoot))
            return out

        files := []
        if FileExist(projectRoot "\README.md")
            files.Push(projectRoot "\README.md")
        docsDir := projectRoot "\docs"
        if DirExist(docsDir) {
            loop files docsDir "\*.md", "FR"
                files.Push(A_LoopFileFullPath)
        }

        for fp in files {
            try {
                txt := FileRead(fp, "UTF-8")
            } catch {
                continue
            }
            SplitPath(fp, &fn)
            lines := StrSplit(StrReplace(txt, "`r`n", "`n"), "`n")
            for idx, ln in lines {
                if RegExMatch(ln, "^(#{1,3})\s+(.+)$", &m) {
                    heading := Trim(m[2])
                    sc := Fuzzy.Score(query, heading " " fn)
                    if (sc >= 0) {
                        snippet := this._CollectSnippet(lines, idx)
                        recBoost := this._recent.Has(fp "#" idx) ? 25 : 0
                        out.Push({
                            title: heading " (" fn ")",
                            url: "",
                            localPath: fp,
                            source: "project-docs",
                            snippet: snippet,
                            rank: 100 + sc + recBoost
                        })
                    }
                }
            }
        }
        return out
    }

    static _CollectSnippet(lines, startIdx) {
        s := ""
        i := startIdx
        limit := Min(lines.Length, startIdx + 5)
        while (i <= limit) {
            s .= (s != "" ? "`n" : "") lines[i]
            i++
        }
        return s
    }

    static SearchDevDocs(query, slug, cacheDir := "", offline := false) {
        out := []
        cDir := (cacheDir != "" ? cacheDir : this.CacheDir()) "\devdocs\" slug
        idxFile := cDir "\index.json"
        dbFile := cDir "\db.json"

        if (!FileExist(idxFile) && !offline) {
            this._FetchDevDocsCache(slug, cDir)
        }
        if !FileExist(idxFile)
            return out

        try {
            idxJson := Json_Parse(FileRead(idxFile, "UTF-8"))
        } catch {
            return out
        }
        if !(idxJson is Map) || !idxJson.Has("entries") || !(idxJson["entries"] is Array)
            return out

        dbMap := ""
        if FileExist(dbFile) {
            try {
                dbParsed := Json_Parse(FileRead(dbFile, "UTF-8"))
                if (dbParsed is Map)
                    dbMap := dbParsed
            } catch {
            }
        }

        for entry in idxJson["entries"] {
            if !(entry is Map)
                continue
            name := entry.Get("name", "")
            path := entry.Get("path", "")
            sc := Fuzzy.Score(query, name)
            if (sc >= 0) {
                url := "https://devdocs.io/" slug "/" path
                snip := (dbMap is Map && dbMap.Has(path)) ? String(dbMap[path]) : name
                recBoost := this._recent.Has(url) ? 25 : 0
                out.Push({
                    title: name " [" slug "]",
                    url: url,
                    localPath: "",
                    source: "devdocs",
                    snippet: snip,
                    rank: 70 + sc + recBoost
                })
            }
        }
        return out
    }

    static _FetchDevDocsCache(slug, cDir) {
        try {
            if !DirExist(cDir)
                DirCreate(cDir)
            body := this._HttpGet("https://devdocs.io/docs/" slug "/index.json", 3000)
            if (body != "") {
                FileAppend(body, cDir "\index.json", "UTF-8")
                return true
            }
        } catch {
        }
        return false
    }

    static SearchMdn(query) {
        out := []
        try {
            enc := this._UrlEncode(query)
            raw := this._HttpGet("https://developer.mozilla.org/api/v1/search?q=" enc "&locale=en-US", 3000)
            if (raw = "")
                return out
            parsed := Json_Parse(raw)
            if (parsed is Map && parsed.Has("documents") && parsed["documents"] is Array) {
                for doc in parsed["documents"] {
                    if !(doc is Map)
                        continue
                    ttl := doc.Get("title", "")
                    mdnUrl := "https://developer.mozilla.org" doc.Get("mdn_url", "")
                    sum := doc.Get("summary", "")
                    out.Push({
                        title: ttl " [MDN]",
                        url: mdnUrl,
                        localPath: "",
                        source: "mdn",
                        snippet: sum,
                        rank: 60 + Max(0, Fuzzy.Score(query, ttl))
                    })
                }
            }
        } catch {
        }
        return out
    }

    static SearchManOrTldr(query) {
        out := []
        res := Exec.Capture('tldr "' query '"', {timeoutMs: 3000})
        if (res.exitCode = 0 && Trim(res.stdout) != "") {
            out.Push({
                title: query " [tldr]",
                url: "",
                localPath: "",
                source: "tldr",
                snippet: res.stdout,
                rank: 55
            })
        }
        return out
    }

    static _HttpGet(url, timeoutMs := 3000) {
        try {
            req := ComObject("WinHttp.WinHttpRequest.5.1")
            req.SetTimeouts(timeoutMs, timeoutMs, timeoutMs, timeoutMs)
            req.Open("GET", url, false)
            req.Send()
            if (req.Status >= 200 && req.Status < 300)
                return req.ResponseText
        } catch {
        }
        return ""
    }

    static _UrlEncode(str) {
        out := ""
        loop parse str {
            c := Ord(A_LoopField)
            if ((c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c = 45 || c = 95 || c = 46 || c = 126)
                out .= A_LoopField
            else
                out .= Format("%{:02X}", c)
        }
        return out
    }
}
