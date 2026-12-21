#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SNIPPETFORGE - EXPANSION ENGINE & NAVIGATION (P5-03)
; ============================================================

class SnippetExpander {
    static _session := {active: false, hwnd: 0, text: "", stops: [], idx: 0, caretOffset: 0, profile: ""}

    static IsSessionActive() {
        if !this._session.active
            return false
        if (WinExist("A") != this._session.hwnd) {
            this.EndSession()
            return false
        }
        return true
    }

    static AppProfile(exe) {
        e := StrLower(String(exe))
        if InStr(e, "code.exe") || InStr(e, "idea") || InStr(e, "pycharm") || InStr(e, "webstorm")
            return {newlineCost: 1, autoIndent: true, name: e}
        return {newlineCost: 1, autoIndent: false, name: e}
    }

    static DetectLeadingIndent(lineText) {
        if RegExMatch(lineText, "^([ \t]+)", &m)
            return m[1]
        return ""
    }

    static ApplyIndent(text, indent) {
        if (indent = "")
            return text
        lines := StrSplit(StrReplace(text, "`r`n", "`n"), "`n")
        out := ""
        for idx, ln in lines {
            out .= (idx > 1 ? "`n" indent : "") ln
        }
        return out
    }

    static VisualLength(textSlice, newlineCost := 1) {
        ; Normalized \n count; on Windows Edit/Scintilla/Monaco, line break is 1 Left/Right step
        s := StrReplace(textSlice, "`r`n", "`n")
        nlCount := 0
        pos := 1
        while (pos := InStr(s, "`n", , pos)) {
            nlCount++
            pos++
        }
        nonNl := StrLen(s) - nlCount
        return nonNl + (nlCount * newlineCost)
    }

    static ComputeMoveSteps(text, fromOffset, toOffset, selLen := 0, newlineCost := 1) {
        if (toOffset >= fromOffset) {
            delta := this.VisualLength(SubStr(text, fromOffset + 1, toOffset - fromOffset), newlineCost)
            dir := "Right"
        } else {
            delta := this.VisualLength(SubStr(text, toOffset + 1, fromOffset - toOffset), newlineCost)
            dir := "Left"
        }
        selSteps := selLen > 0 ? this.VisualLength(SubStr(text, toOffset + 1, selLen), newlineCost) : 0
        return {dir: dir, count: delta, selectCount: selSteps}
    }

    static BuildSendKeys(moveSpec) {
        keys := ""
        if (moveSpec.count > 0)
            keys .= "{" moveSpec.dir " " moveSpec.count "}"
        if (moveSpec.selectCount > 0)
            keys .= "+{Right " moveSpec.selectCount "}"
        return keys
    }

    static ExpandAndStart(parsed, hwnd, exe := "", replacePrefixLen := 0) {
        this.EndSession()
        profile := this.AppProfile(exe)
        if (replacePrefixLen > 0)
            SendInput("+{Left " replacePrefixLen "}{Backspace}")

        this._PasteText(parsed.text)
        totalLen := StrLen(parsed.text)

        if (parsed.stops.Length = 0)
            return

        this._session := {
            active: true,
            hwnd: hwnd,
            text: parsed.text,
            stops: parsed.stops,
            idx: 1,
            caretOffset: totalLen,
            profile: profile
        }
        this._MoveToStop(1)
    }

    static NextStop() {
        if !this.IsSessionActive()
            return
        if (this._session.idx >= this._session.stops.Length) {
            this.EndSession()
            return
        }
        this._session.idx++
        this._MoveToStop(this._session.idx)
        if (this._session.stops[this._session.idx].index = 0)
            this.EndSession()
    }

    static PrevStop() {
        if !this.IsSessionActive()
            return
        if (this._session.idx <= 1)
            return
        this._session.idx--
        this._MoveToStop(this._session.idx)
    }

    static EndSession() {
        this._session.active := false
    }

    static _MoveToStop(stopIdx) {
        st := this._session.stops[stopIdx]
        mv := this.ComputeMoveSteps(this._session.text, this._session.caretOffset, st.offset, st.length, this._session.profile.newlineCost)
        keys := this.BuildSendKeys(mv)
        if (keys != "")
            SendInput(keys)
        this._session.caretOffset := st.offset + st.length
    }

    static _PasteText(text) {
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
}

#HotIf SnippetExpander.IsSessionActive()
Tab::SnippetExpander.NextStop()
+Tab::SnippetExpander.PrevStop()
Esc::SnippetExpander.EndSession()
#HotIf
