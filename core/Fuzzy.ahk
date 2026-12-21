#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK FUZZY MATCHER MODULE
; ============================================================
;
; Fast subsequence fuzzy matching with word-start, camelCase,
; consecutive, path-separator, and smart-case bonuses.
;
; Public interface:
;   Fuzzy.Score(query, text)              -> Integer (>= 0) or -1
;   Fuzzy.Filter(query, items, getText?)  -> Array of matching items, sorted
;
; Multi-field weighting:
;   getText(item) may return a String, or an Object {title, subtitle?}
;   (or Map with "title"/"subtitle"), where title is weighted higher.
;
; ============================================================

class Fuzzy {
    static _BONUS_WORD_START := 14
    static _BONUS_PATH_SEP := 16
    static _BONUS_CAMEL := 12
    static _BONUS_CONSECUTIVE := 18
    static _BONUS_EXACT_CASE := 4
    static _BONUS_PREFIX := 18
    static _PENALTY_GAP := 1
    static _PENALTY_LENGTH := 1

    ; --------------------------------------------------------
    ; 1. SCORE - Score query against text (-1 if no match)
    ; --------------------------------------------------------
    static Score(query, text) {
        if (query = "")
            return 0
        if (text = "")
            return -1

        qLen := StrLen(query)
        tLen := StrLen(text)
        if (qLen > tLen)
            return -1

        ; Smart-case: case-sensitive if query has any uppercase char.
        caseSense := (query !== StrLower(query))

        ; Fast native C++ subsequence pre-check via InStr.
        pos := 0
        qChars := []
        loop qLen {
            ch := SubStr(query, A_Index, 1)
            qChars.Push(ch)
            pos := InStr(text, ch, caseSense, pos + 1)
            if (!pos)
                return -1
        }

        ; Fast path for exact / prefix match.
        if (tLen = qLen && (caseSense ? (text == query) : (text = query)))
            return 10000

        ; Greedy match preferring word boundaries and consecutive runs.
        score := 100
        tPos := 1
        prevMatchPos := 0

        for i, qCh in qChars {
            bestPos := 0
            bestCharScore := -999999
            searchFrom := tPos

            ; Check up to 3 candidate occurrences to prefer word boundaries.
            loop 3 {
                cand := InStr(text, qCh, caseSense, searchFrom)
                if (!cand)
                    break

                ; Ensure remaining query chars can still fit.
                if (tLen - cand < qLen - i)
                    break

                cScore := 0
                if (cand = 1) {
                    cScore += this._BONUS_PREFIX + this._BONUS_WORD_START
                } else {
                    prevCh := SubStr(text, cand - 1, 1)
                    curCh := SubStr(text, cand, 1)
                    if (prevCh = "\" || prevCh = "/") {
                        cScore += this._BONUS_PATH_SEP
                    } else if (prevCh = " " || prevCh = "-" || prevCh = "_" || prevCh = "." || prevCh = ":") {
                        cScore += this._BONUS_WORD_START
                    } else if (IsUpper(curCh) && IsLower(prevCh)) {
                        cScore += this._BONUS_CAMEL
                    }
                }

                if (prevMatchPos > 0 && cand = prevMatchPos + 1)
                    cScore += this._BONUS_CONSECUTIVE

                if (SubStr(text, cand, 1) == qCh)
                    cScore += this._BONUS_EXACT_CASE

                if (prevMatchPos > 0)
                    cScore -= (cand - prevMatchPos - 1) * this._PENALTY_GAP
                else
                    cScore -= (cand - 1) * this._PENALTY_GAP

                if (cScore > bestCharScore) {
                    bestCharScore := cScore
                    bestPos := cand
                }

                ; If this occurrence is already a word start or consecutive, take it.
                if (cScore >= this._BONUS_CONSECUTIVE)
                    break

                searchFrom := cand + 1
            }

            if (!bestPos)
                return -1

            score += bestCharScore
            prevMatchPos := bestPos
            tPos := bestPos + 1
        }

        ; Mild length penalty so shorter/tighter matches win ties.
        score -= tLen * this._PENALTY_LENGTH
        return score < 0 ? 0 : score
    }

    ; --------------------------------------------------------
    ; 2. FILTER - Filter and sort items by fuzzy score
    ; --------------------------------------------------------
    static Filter(query, items, getText := "") {
        if !(items is Array)
            return []

        if (query = "") {
            out := []
            for item in items
                out.Push(item)
            return out
        }

        hasGetter := (getText != "" && (getText is Func || getText is Closure))
        qLen := StrLen(query)
        caseSense := (query !== StrLower(query))
        firstChar := SubStr(query, 1, 1)

        ; Build fixed-width sortable lines: "<paddedScore>:<invIndex>:<index>"
        ; Using native Sort() keeps 5k-item filtering well under 50 ms.
        lines := ""
        count := items.Length

        for idx, item in items {
            raw := hasGetter ? getText.Call(item) : item

            if (raw is String) {
                ; Ultra-fast first-char native reject before calling Score.
                if !InStr(raw, firstChar, caseSense)
                    continue
                if (qLen = 1) {
                    s := this.Score(query, raw)
                } else {
                    s := this.Score(query, raw)
                }
            } else if (IsObject(raw)) {
                s := this._ScoreFields(query, raw, firstChar, caseSense)
            } else {
                continue
            }

            if (s < 0)
                continue

            lines .= Format("{:010d}:{:07d}:{}`n", s + 1000000, 9999999 - idx, idx)
        }

        if (lines = "")
            return []

        sorted := Sort(RTrim(lines, "`n"), "R")
        result := []

        loop parse sorted, "`n" {
            if (A_LoopField = "")
                continue
            parts := StrSplit(A_LoopField, ":")
            result.Push(items[Integer(parts[3])])
        }

        return result
    }

    static _ScoreFields(query, obj, firstChar, caseSense) {
        title := ""
        subtitle := ""

        if (obj is Map) {
            title := obj.Has("title") ? String(obj["title"]) : ""
            subtitle := obj.Has("subtitle") ? String(obj["subtitle"]) : ""
        } else {
            title := obj.HasOwnProp("title") ? String(obj.title) : ""
            subtitle := obj.HasOwnProp("subtitle") ? String(obj.subtitle) : ""
        }

        tScore := (title != "" && InStr(title, firstChar, caseSense))
            ? this.Score(query, title)
            : -1

        sScore := (subtitle != "" && InStr(subtitle, firstChar, caseSense))
            ? this.Score(query, subtitle)
            : -1

        if (tScore < 0 && sScore < 0)
            return -1

        if (tScore >= 0)
            return (tScore * 2) + (sScore >= 0 ? (sScore // 4) : 0) + 500

        return sScore
    }
}
