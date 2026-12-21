#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE UTILITY BELT (Regex, Diff, Cron)
; ============================================================

class UtilityBelt {
    ; --------------------------------------------------------
    ; 1. REGEX TESTER (PCRE via RegExMatch)
    ; --------------------------------------------------------
    static RegexTest(pattern, text, flags := "") {
        if (pattern = "")
            return {matches: [], highlighted: text, error: ""}

        pcrePat := (flags != "") ? (flags ")" pattern) : pattern

        matches := []
        highlighted := ""
        pos := 1
        lastEnd := 1

        try {
            while RegExMatch(text, pcrePat, &m, pos) {
                if (m.Pos > lastEnd)
                    highlighted .= SubStr(text, lastEnd, m.Pos - lastEnd)
                highlighted .= "[" m[0] "]"
                lastEnd := m.Pos + m.Len

                groups := []
                loop m.Count
                    groups.Push(m[A_Index])
                matches.Push({match: m[0], pos: m.Pos, len: m.Len, groups: groups})

                pos := m.Pos + Max(1, m.Len)
                if (m.Len = 0 && pos > StrLen(text))
                    break
            }
            if (lastEnd <= StrLen(text))
                highlighted .= SubStr(text, lastEnd)
        } catch as e {
            return {matches: [], highlighted: "", error: e.Message}
        }

        return {matches: matches, highlighted: highlighted, error: ""}
    }

    ; --------------------------------------------------------
    ; 2. UNIFIED LINE DIFF (LCS)
    ; --------------------------------------------------------
    static UnifiedDiff(textA, textB) {
        a := StrSplit(StrReplace(textA, "`r`n", "`n"), "`n")
        b := StrSplit(StrReplace(textB, "`r`n", "`n"), "`n")
        m := a.Length
        n := b.Length

        ; DP LCS table
        dp := []
        loop m + 1 {
            row := []
            loop n + 1
                row.Push(0)
            dp.Push(row)
        }

        i := m
        while (i >= 1) {
            j := n
            while (j >= 1) {
                if (a[i] == b[j])
                    dp[i][j] := 1 + dp[i + 1][j + 1]
                else
                    dp[i][j] := Max(dp[i + 1][j], dp[i][j + 1])
                j -= 1
            }
            i -= 1
        }

        out := "--- a`r`n+++ b"
        i := 1
        j := 1
        while (i <= m || j <= n) {
            if (i <= m && j <= n && a[i] == b[j]) {
                out .= "`r`n  " a[i]
                i += 1
                j += 1
            } else if (j <= n && (i > m || dp[i][j + 1] >= dp[i + 1][j])) {
                out .= "`r`n+ " b[j]
                j += 1
            } else {
                out .= "`r`n- " a[i]
                i += 1
            }
        }
        return out
    }

    ; --------------------------------------------------------
    ; 3. CRON EXPLAINER & NEXT-N-RUNS (5-field UTC)
    ; --------------------------------------------------------
    static ExplainCron(expr) {
        fields := this._SplitCronFields(expr)
        if (fields.Length != 5)
            throw Error("Cron expression must have 5 fields (min hour dom month dow)")

        return "Minute: " fields[1]
            . " | Hour: " fields[2]
            . " | Day: " fields[3]
            . " | Month: " fields[4]
            . " | Weekday: " fields[5]
    }

    static NextCronRuns(expr, count := 5, fromStamp := "") {
        fields := this._SplitCronFields(expr)
        if (fields.Length != 5)
            throw Error("Cron expression must have 5 fields")

        mins := this._ParseCronField(fields[1], 0, 59)
        hrs := this._ParseCronField(fields[2], 0, 23)
        doms := this._ParseCronField(fields[3], 1, 31)
        mons := this._ParseCronField(fields[4], 1, 12)
        dows := this._ParseCronField(fields[5], 0, 6)

        cur := (fromStamp != "") ? fromStamp : A_NowUTC
        ; Advance to next whole minute
        cur := DateAdd(SubStr(cur, 1, 12) "00", 1, "Minutes")

        runs := []
        checked := 0
        maxIter := 525600 ; 1 year of minutes cap
        while (runs.Length < count && checked < maxIter) {
            mm := Integer(SubStr(cur, 11, 2))
            hh := Integer(SubStr(cur, 9, 2))
            dd := Integer(SubStr(cur, 7, 2))
            mo := Integer(SubStr(cur, 5, 2))
            ; AHK WDay: 1=Sun..7=Sat -> Cron 0=Sun..6=Sat
            wd := Integer(FormatTime(cur, "WDay")) - 1

            if (mins.Has(mm) && hrs.Has(hh) && mons.Has(mo) && (doms.Has(dd) || fields[3] = "*") && (dows.Has(wd) || fields[5] = "*")) {
                if (doms.Has(dd) && dows.Has(wd))
                    runs.Push(FormatTime(cur, "yyyy-MM-ddTHH:mm:00") "Z")
            }
            cur := DateAdd(cur, 1, "Minutes")
            checked += 1
        }
        return runs
    }

    static _SplitCronFields(expr) {
        parts := []
        for _, p in StrSplit(Trim(RegExReplace(expr, "\s+", " ")), " ") {
            if (p != "")
                parts.Push(p)
        }
        return parts
    }

    static _ParseCronField(field, minVal, maxVal) {
        set := Map()
        for _, seg in StrSplit(field, ",") {
            step := 1
            rangePart := seg
            if InStr(seg, "/") {
                sp := StrSplit(seg, "/")
                rangePart := sp[1]
                step := Max(1, Integer(sp[2]))
            }
            if (rangePart = "*") {
                lo := minVal
                hi := maxVal
            } else if InStr(rangePart, "-") {
                rp := StrSplit(rangePart, "-")
                lo := Integer(rp[1])
                hi := Integer(rp[2])
            } else {
                lo := Integer(rangePart)
                hi := lo
            }
            v := lo
            while (v <= hi) {
                if (v >= minVal && v <= maxVal)
                    set[v] := true
                v += step
            }
        }
        return set
    }

    ; --------------------------------------------------------
    ; 4. INTERACTIVE PANELS
    ; --------------------------------------------------------
    static OpenRegexTester(initialText := "") {
        g := Gui("+AlwaysOnTop -DPIScale", "DevDeck - Regex Tester")
        g.Add("Text", , "Pattern (PCRE):")
        patEdit := g.Add("Edit", "w520", "\b\w+\b")
        g.Add("Text", , "Test Text:")
        txtEdit := g.Add("Edit", "w520 h120 Multi", initialText)
        g.Add("Text", , "Matches Preview:")
        outEdit := g.Add("Edit", "w520 h140 Multi ReadOnly")

        refresh := (*) => (
            r := UtilityBelt.RegexTest(patEdit.Value, txtEdit.Value),
            outEdit.Value := r.error != "" ? ("ERROR: " r.error) : (r.matches.Length " matches`r`n`r`n" r.highlighted)
        )
        patEdit.OnEvent("Change", refresh)
        txtEdit.OnEvent("Change", refresh)
        refresh()
        g.Show()
    }

    static OpenDiffTool(textA := "", textB := "") {
        g := Gui("+AlwaysOnTop -DPIScale", "DevDeck - Diff")
        g.Add("Text", , "Original (A) / Modified (B):")
        edA := g.Add("Edit", "w260 h140 Multi", textA)
        edB := g.Add("Edit", "x+8 w260 h140 Multi", textB)
        out := g.Add("Edit", "xm w528 h180 Multi ReadOnly")
        refresh := (*) => (out.Value := UtilityBelt.UnifiedDiff(edA.Value, edB.Value))
        edA.OnEvent("Change", refresh)
        edB.OnEvent("Change", refresh)
        refresh()
        g.Show()
    }

    static OpenCronExplainer(initialExpr := "*/15 * * * *") {
        g := Gui("+AlwaysOnTop -DPIScale", "DevDeck - Cron Explainer")
        g.Add("Text", , "5-field Cron Expression (UTC):")
        ed := g.Add("Edit", "w420", initialExpr)
        out := g.Add("Edit", "w420 h160 Multi ReadOnly")
        refresh := (*) => (
            out.Value := UtilityBelt._SafeCronSummary(ed.Value)
        )
        ed.OnEvent("Change", refresh)
        refresh()
        g.Show()
    }

    static _SafeCronSummary(expr) {
        try {
            exp := this.ExplainCron(expr)
            runs := this.NextCronRuns(expr, 5)
            txt := exp "`r`n`r`nNext 5 runs (UTC):"
            for r in runs
                txt .= "`r`n  " r
            return txt
        } catch as e {
            return "ERROR: " e.Message
        }
    }
}
