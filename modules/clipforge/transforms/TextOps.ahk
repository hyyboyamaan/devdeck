#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE - TEXT, CASE, LINE & EXTRACT TRANSFORMS
; ============================================================

class TextTransforms {
    static _SplitWords(text) {
        s := RegExReplace(text, "([a-z0-9])([A-Z])", "$1 $2")
        s := RegExReplace(s, "[_\-\s.]+", " ")
        words := []
        for _, w in StrSplit(Trim(s), " ") {
            if (w != "")
                words.Push(StrLower(w))
        }
        return words
    }

    static ToCamel(text) {
        words := this._SplitWords(text)
        out := ""
        for i, w in words
            out .= (i = 1) ? w : (StrUpper(SubStr(w, 1, 1)) SubStr(w, 2))
        return out
    }

    static ToPascal(text) {
        words := this._SplitWords(text)
        out := ""
        for w in words
            out .= StrUpper(SubStr(w, 1, 1)) SubStr(w, 2)
        return out
    }

    static ToSnake(text) {
        words := this._SplitWords(text)
        out := ""
        for i, w in words
            out .= (i > 1 ? "_" : "") w
        return out
    }

    static ToKebab(text) {
        words := this._SplitWords(text)
        out := ""
        for i, w in words
            out .= (i > 1 ? "-" : "") w
        return out
    }

    static ToConstant(text) {
        return StrUpper(this.ToSnake(text))
    }

    static SortLines(text, numeric := false) {
        norm := StrReplace(text, "`r`n", "`n")
        opts := numeric ? "N" : ""
        return StrReplace(Sort(norm, opts), "`n", "`r`n")
    }

    static DedupeLines(text) {
        seen := Map()
        out := []
        for _, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            if !seen.Has(ln) {
                seen[ln] := true
                out.Push(ln)
            }
        }
        return this._Join(out, "`r`n")
    }

    static ReverseLines(text) {
        lines := StrSplit(StrReplace(text, "`r`n", "`n"), "`n")
        out := []
        loop lines.Length
            out.Push(lines[lines.Length - A_Index + 1])
        return this._Join(out, "`r`n")
    }

    static TrimLines(text) {
        out := []
        for _, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n")
            out.Push(Trim(ln))
        return this._Join(out, "`r`n")
    }

    static NumberLines(text) {
        out := []
        for i, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n")
            out.Push(i ": " ln)
        return this._Join(out, "`r`n")
    }

    static JoinLines(text, delim := ", ") {
        lines := []
        for _, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t != "")
                lines.Push(t)
        }
        return this._Join(lines, delim)
    }

    static SplitToLines(text, delim := ",") {
        out := []
        for _, part in StrSplit(text, delim)
            out.Push(Trim(part))
        return this._Join(out, "`r`n")
    }

    static ExtractMatches(text, pattern) {
        out := []
        seen := Map()
        pos := 1
        while RegExMatch(text, pattern, &m, pos) {
            val := m[0]
            if !seen.Has(val) {
                seen[val] := true
                out.Push(val)
            }
            pos := m.Pos + Max(1, m.Len)
        }
        return this._Join(out, "`r`n")
    }

    static _Join(arr, delim) {
        out := ""
        for i, v in arr
            out .= (i > 1 ? delim : "") v
        return out
    }

    static RegisterAll() {
        TransformRegistry.Register({id: "case-camel", title: "camelCase", group: "Case", description: "Convert to camelCase", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ToCamel(t), error: ""}})
        TransformRegistry.Register({id: "case-pascal", title: "PascalCase", group: "Case", description: "Convert to PascalCase", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ToPascal(t), error: ""}})
        TransformRegistry.Register({id: "case-snake", title: "snake_case", group: "Case", description: "Convert to snake_case", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ToSnake(t), error: ""}})
        TransformRegistry.Register({id: "case-kebab", title: "kebab-case", group: "Case", description: "Convert to kebab-case", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ToKebab(t), error: ""}})
        TransformRegistry.Register({id: "case-constant", title: "CONSTANT_CASE", group: "Case", description: "Convert to CONSTANT_CASE", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ToConstant(t), error: ""}})

        TransformRegistry.Register({id: "lines-sort", title: "Sort Lines", group: "Lines", description: "Sort lines alphabetically", accepts: (t) => InStr(t, "`n") ? 0.5 : 0.1, run: (t, o := "") => {text: TextTransforms.SortLines(t, false), error: ""}})
        TransformRegistry.Register({id: "lines-sort-num", title: "Sort Lines (Numeric)", group: "Lines", description: "Sort lines numerically", accepts: (t) => InStr(t, "`n") ? 0.4 : 0.1, run: (t, o := "") => {text: TextTransforms.SortLines(t, true), error: ""}})
        TransformRegistry.Register({id: "lines-dedupe", title: "Deduplicate Lines", group: "Lines", description: "Remove duplicate lines", accepts: (t) => InStr(t, "`n") ? 0.5 : 0.1, run: (t, o := "") => {text: TextTransforms.DedupeLines(t), error: ""}})
        TransformRegistry.Register({id: "lines-reverse", title: "Reverse Lines", group: "Lines", description: "Reverse line order", accepts: (t) => InStr(t, "`n") ? 0.4 : 0.1, run: (t, o := "") => {text: TextTransforms.ReverseLines(t), error: ""}})
        TransformRegistry.Register({id: "lines-trim", title: "Trim Lines", group: "Lines", description: "Trim whitespace per line", accepts: (t) => InStr(t, "`n") ? 0.4 : 0.1, run: (t, o := "") => {text: TextTransforms.TrimLines(t), error: ""}})
        TransformRegistry.Register({id: "lines-number", title: "Number Lines", group: "Lines", description: "Prefix lines with 1: 2: ...", accepts: (t) => InStr(t, "`n") ? 0.3 : 0.1, run: (t, o := "") => {text: TextTransforms.NumberLines(t), error: ""}})
        TransformRegistry.Register({id: "lines-join", title: "Join Lines", group: "Lines", description: "Join lines with delimiter", accepts: (t) => InStr(t, "`n") ? 0.4 : 0.1, run: (t, o := "") => {text: TextTransforms.JoinLines(t, IsObject(o) && o.HasOwnProp("delim") ? o.delim : ", "), error: ""}})
        TransformRegistry.Register({id: "lines-split", title: "Split to Lines", group: "Lines", description: "Split text on delimiter", accepts: (t) => InStr(t, ",") ? 0.4 : 0.1, run: (t, o := "") => {text: TextTransforms.SplitToLines(t, IsObject(o) && o.HasOwnProp("delim") ? o.delim : ","), error: ""}})

        TransformRegistry.Register({id: "extract-uuids", title: "Extract UUIDs", group: "Extract", description: "Extract unique UUIDs", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ExtractMatches(t, "i)\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b"), error: ""}})
        TransformRegistry.Register({id: "extract-emails", title: "Extract Emails", group: "Extract", description: "Extract unique email addresses", accepts: (t) => InStr(t, "@") ? 0.6 : 0.1, run: (t, o := "") => {text: TextTransforms.ExtractMatches(t, "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"), error: ""}})
        TransformRegistry.Register({id: "extract-urls", title: "Extract URLs", group: "Extract", description: "Extract unique http/https URLs", accepts: (t) => InStr(t, "http") ? 0.6 : 0.1, run: (t, o := "") => {text: TextTransforms.ExtractMatches(t, "https?://[^\s<>`"]+"), error: ""}})
        TransformRegistry.Register({id: "extract-ips", title: "Extract IPv4s", group: "Extract", description: "Extract unique IPv4 addresses", accepts: (t) => 0.3, run: (t, o := "") => {text: TextTransforms.ExtractMatches(t, "\b(?:\d{1,3}\.){3}\d{1,3}\b"), error: ""}})
    }
}
