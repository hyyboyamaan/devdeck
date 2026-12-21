#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK LOGTAIL - FILTERING, MERGING & LIVE UI (P5-06)
; ============================================================

#Include "Tailer.ahk"

class LogFilter {
    static DetectLevel(text, customRules := "") {
        if (customRules is Array) {
            for r in customRules {
                if IsObject(r) && RegExMatch(text, r.pattern)
                    return r.level
            }
        }
        if RegExMatch(text, "i)\b(ERROR|FATAL|CRITICAL|PANIC|EXCEPTION)\b")
            return "ERROR"
        if RegExMatch(text, "i)\b(WARN|WARNING)\b")
            return "WARN"
        if RegExMatch(text, "i)\b(INFO)\b")
            return "INFO"
        if RegExMatch(text, "i)\b(DEBUG|TRACE)\b")
            return "DEBUG"
        return ""
    }

    static ParseTimestamp(text) {
        if RegExMatch(text, "(\d{4})[-/](\d{2})[-/](\d{2})[T ](\d{2}:\d{2}:\d{2})", &m)
            return m[1] "-" m[2] "-" m[3] " " m[4]
        if RegExMatch(text, "\b(\d{2}:\d{2}:\d{2})\b", &m)
            return "0000-00-00 " m[1]
        return ""
    }

    static FilterLines(lines, query := "", opts := "") {
        isRegex := IsObject(opts) && opts.HasOwnProp("regex") ? !!opts.regex : false
        caseSens := IsObject(opts) && opts.HasOwnProp("caseSensitive") ? !!opts.caseSensitive : false
        invert := IsObject(opts) && opts.HasOwnProp("invert") ? !!opts.invert : false
        level := IsObject(opts) && opts.HasOwnProp("level") ? StrUpper(opts.level) : ""

        rxPat := ""
        if (isRegex && query != "") {
            rxPat := (caseSens ? "" : "i)") query
            try {
                RegExMatch("test", rxPat)
            } catch as e {
                return {ok: false, error: "Invalid regex: " e.Message, lines: []}
            }
        }

        out := []
        for idx, ln in lines {
            txt := IsObject(ln) ? ln.text : String(ln)
            if (level != "") {
                if (this.DetectLevel(txt) != level)
                    continue
            }
            matched := true
            if (query != "") {
                if (isRegex)
                    matched := RegExMatch(txt, rxPat) > 0
                else
                    matched := InStr(txt, query, caseSens ? 1 : 0) > 0
            }
            if (invert)
                matched := !matched
            if (matched)
                out.Push(ln)
        }
        return {ok: true, error: "", lines: out}
    }

    static MergeSources(sourceEntries) {
        merged := []
        for se in sourceEntries {
            src := se.source
            for ln in se.lines {
                txt := IsObject(ln) ? ln.text : String(ln)
                ts := this.ParseTimestamp(txt)
                merged.Push({source: src, text: txt, ts: ts, level: this.DetectLevel(txt)})
            }
        }
        ; Insertion sort by timestamp when both items have timestamps
        i := 2
        while (i <= merged.Length) {
            cur := merged[i]
            j := i - 1
            while (j >= 1 && cur.ts != "" && merged[j].ts != "" && StrCompare(merged[j].ts, cur.ts) > 0) {
                merged[j + 1] := merged[j]
                j--
            }
            merged[j + 1] := cur
            i++
        }
        return merged
    }

    static JumpToTimestamp(lines, targetTs) {
        for idx, ln in lines {
            txt := IsObject(ln) ? ln.text : String(ln)
            ts := IsObject(ln) && ln.HasOwnProp("ts") ? ln.ts : this.ParseTimestamp(txt)
            if (ts != "" && StrCompare(ts, targetTs) >= 0)
                return idx
        }
        return 0
    }
}

class LogTailModule extends Module {
    _gui := ""
    _lv := ""
    _edtFilter := ""
    _chkRegex := ""
    _chkCase := ""
    _chkInvert := ""
    _chkAutoScroll := ""
    _lblStatus := ""
    _tailers := []
    _timerFn := ""
    _merged := []
    _filtered := []

    __New() {
        this.name := "logtail"
        this.title := "LogTail"
        this.defaultHotkey := "^!l"
    }

    Init(cfg) {
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        sources := this._LoadSources(ctx.projectRoot)
        if (sources.Length = 0) {
            sources.Push({name: "devdeck", path: EnvGet("LOCALAPPDATA") "\DevDeck\devdeck.log"})
        }
        this.OpenViewer(sources)
    }

    _LoadSources(projectRoot) {
        out := []
        cfg := Config.Module("logtail", projectRoot)
        if (cfg is Map && cfg.Has("sources") && cfg["sources"] is Array) {
            for idx, s in cfg["sources"] {
                if (s is Map && s.Has("path"))
                    out.Push({name: s.Get("name", "src" idx), path: s["path"]})
                else if (s is String)
                    out.Push({name: "src" idx, path: s})
            }
        }
        return out
    }

    OpenViewer(sources) {
        this.CloseViewer()
        this._tailers := []
        for s in sources {
            this._tailers.Push({name: s.name, tailer: LogTailer(s.path)})
        }

        g := Gui("+Resize +MinSize600x400", "DevDeck LogTail")
        g.SetFont("s9", "Consolas")
        this._edtFilter := g.Add("Edit", "w320 vFilter")
        this._chkRegex := g.Add("CheckBox", "x+8 yp+3", "Regex")
        this._chkCase := g.Add("CheckBox", "x+8", "Case")
        this._chkInvert := g.Add("CheckBox", "x+8", "Invert")
        this._chkAutoScroll := g.Add("CheckBox", "x+8 Checked", "Auto-scroll")
        btnCopy := g.Add("Button", "x+10 yp-3", "Copy Matching")
        this._lblStatus := g.Add("Text", "xm w760 cRed", "")
        this._lv := g.Add("ListView", "xm w760 h420 -Multi", ["Source", "Level", "Line"])
        this._lv.ModifyCol(1, 90)
        this._lv.ModifyCol(2, 65)
        this._lv.ModifyCol(3, 590)

        this._edtFilter.OnEvent("Change", (*) => this._RefreshView())
        this._chkRegex.OnEvent("Click", (*) => this._RefreshView())
        this._chkCase.OnEvent("Click", (*) => this._RefreshView())
        this._chkInvert.OnEvent("Click", (*) => this._RefreshView())
        btnCopy.OnEvent("Click", (*) => this._CopyMatching())
        g.OnEvent("Close", (*) => this.CloseViewer())
        g.OnEvent("Escape", (*) => this.CloseViewer())

        this._gui := g
        g.Show("w790 h500")
        this._PollTick()
        this._timerFn := () => this._PollTick()
        SetTimer(this._timerFn, 250)
    }

    CloseViewer() {
        if (this._timerFn != "") {
            SetTimer(this._timerFn, 0)
            this._timerFn := ""
        }
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
    }

    _PollTick() {
        if !IsObject(this._gui)
            return
        changed := false
        entries := []
        for item in this._tailers {
            newL := item.tailer.Poll()
            if (newL.Length > 0)
                changed := true
            entries.Push({source: item.name, lines: item.tailer.Lines()})
        }
        if (changed || this._merged.Length = 0) {
            this._merged := LogFilter.MergeSources(entries)
            this._RefreshView()
        }
    }

    _RefreshView() {
        if !IsObject(this._lv)
            return
        opts := {
            regex: this._chkRegex.Value,
            caseSensitive: this._chkCase.Value,
            invert: this._chkInvert.Value
        }
        res := LogFilter.FilterLines(this._merged, this._edtFilter.Value, opts)
        if !res.ok {
            this._lblStatus.Text := res.error
            return
        }
        this._lblStatus.Text := res.lines.Length " / " this._merged.Length " lines"
        this._filtered := res.lines
        this._lv.Opt("-Redraw")
        this._lv.Delete()
        ; Show up to last 2000 visible rows for snappy ListView rendering
        startIdx := Max(1, res.lines.Length - 1999)
        i := startIdx
        while (i <= res.lines.Length) {
            ln := res.lines[i]
            this._lv.Add("", ln.source, ln.level, ln.text)
            i++
        }
        this._lv.Opt("+Redraw")
        if (this._chkAutoScroll.Value && this._lv.GetCount() > 0)
            this._lv.Modify(this._lv.GetCount(), "Vis")
    }

    _CopyMatching() {
        out := ""
        for ln in this._filtered
            out .= ln.text "`r`n"
        A_Clipboard := out
    }
}
