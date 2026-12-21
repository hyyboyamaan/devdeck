#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK SNIPPETFORGE - VS CODE SNIPPET PARSER (P5-01)
; ============================================================

class SnippetParser {
    static ParseFile(filePath, defaultScope := "") {
        if !FileExist(filePath)
            return []
        try {
            raw := FileRead(filePath, "UTF-8")
            return this.ParseJson(raw, defaultScope)
        } catch as e {
            Log.Error("SnippetParser.ParseFile failed: " e.Message)
            return []
        }
    }

    static ParseJson(jsonText, defaultScope := "") {
        snippets := []
        parsed := ""
        try {
            parsed := Json_Parse(jsonText)
        } catch {
            return snippets
        }
        if !(parsed is Map)
            return snippets

        for name, entry in parsed {
            if !(entry is Map)
                continue
            if !entry.Has("prefix") || !entry.Has("body")
                continue

            rawPrefix := entry["prefix"]
            prefixes := (rawPrefix is Array) ? rawPrefix : [String(rawPrefix)]
            rawBody := entry["body"]
            bodyText := ""
            if (rawBody is Array) {
                for idx, line in rawBody
                    bodyText .= (idx > 1 ? "`n" : "") String(line)
            } else {
                bodyText := String(rawBody)
            }

            desc := entry.Has("description") ? String(entry["description"]) : ""
            scope := entry.Has("scope") ? String(entry["scope"]) : defaultScope

            snippets.Push({
                name: String(name),
                prefixes: prefixes,
                prefix: prefixes.Length > 0 ? String(prefixes[1]) : "",
                body: bodyText,
                description: desc,
                scope: scope
            })
        }
        return snippets
    }

    static ResolveVariables(vars := "") {
        v := Map()
        v["CURRENT_YEAR"] := FormatTime(, "yyyy")
        v["CURRENT_MONTH"] := FormatTime(, "MM")
        v["CURRENT_DATE"] := FormatTime(, "dd")
        v["CURRENT_HOUR"] := FormatTime(, "HH")
        v["CURRENT_MINUTE"] := FormatTime(, "mm")
        v["CLIPBOARD"] := A_Clipboard
        v["RANDOM"] := Format("{:06d}", Random(0, 999999))
        v["UUID"] := this._NewUuid()
        v["LINE_COMMENT"] := "//"
        v["TM_FILENAME"] := ""
        v["TM_FILENAME_BASE"] := ""
        v["TM_DIRECTORY"] := ""
        v["WORKSPACE_NAME"] := ""

        if (vars is Map) {
            for k, val in vars
                v[StrUpper(String(k))] := String(val)
        }
        return v
    }

    static _NewUuid() {
        buf := Buffer(16, 0)
        DllCall("ole32\CoCreateGuid", "ptr", buf.Ptr)
        out := Buffer(80, 0)
        DllCall("ole32\StringFromGUID2", "ptr", buf.Ptr, "ptr", out.Ptr, "int", 40)
        s := StrGet(out.Ptr, "UTF-16")
        return StrLower(Trim(s, "{}"))
    }

    static ParseBody(body, vars := "") {
        vMap := (vars is Map) ? this.ResolveVariables(vars) : this.ResolveVariables()
        stopsByIdx := Map()
        res := this._ParseSegment(String(body), 1, StrLen(body), 0, vMap, stopsByIdx)

        ; Sort stops: 1..N ascending, then 0 last
        ordered := []
        keys := []
        hasZero := false
        for idx, st in stopsByIdx {
            if (idx = 0)
                hasZero := true
            else
                keys.Push(idx)
        }
        ; Insertion sort numeric keys
        i := 2
        while (i <= keys.Length) {
            k := keys[i]
            j := i - 1
            while (j >= 1 && keys[j] > k) {
                keys[j + 1] := keys[j]
                j--
            }
            keys[j + 1] := k
            i++
        }
        for k in keys
            ordered.Push(stopsByIdx[k])
        if (hasZero)
            ordered.Push(stopsByIdx[0])

        return {text: res.text, stops: ordered}
    }

    static _ParseSegment(src, startPos, endPos, baseOffset, vMap, stopsByIdx) {
        out := ""
        i := startPos
        while (i <= endPos) {
            ch := SubStr(src, i, 1)
            if (ch = "\" && i < endPos) {
                nxt := SubStr(src, i + 1, 1)
                if (nxt = "$" || nxt = "\" || nxt = "}") {
                    out .= nxt
                    i += 2
                    continue
                }
            }

            if (ch != "$") {
                out .= ch
                i++
                continue
            }

            ; '$' token
            if (i = endPos) {
                out .= "$"
                i++
                continue
            }

            nxt := SubStr(src, i + 1, 1)
            ; 1. Simple $N
            if IsDigit(nxt) {
                numEnd := i + 1
                while (numEnd <= endPos && IsDigit(SubStr(src, numEnd, 1)))
                    numEnd++
                idxNum := Integer(SubStr(src, i + 1, numEnd - (i + 1)))
                defMirror := stopsByIdx.Has(idxNum) ? stopsByIdx[idxNum].default : ""
                off := baseOffset + StrLen(out)
                out .= defMirror
                this._RecordStop(stopsByIdx, idxNum, off, StrLen(defMirror), defMirror, [])
                i := numEnd
                continue
            }

            ; 2. Simple $VAR
            if (RegExMatch(SubStr(src, i + 1, endPos - i), "^([A-Za-z_][A-Za-z0-9_]*)", &m)) {
                varName := m[1]
                val := vMap.Has(varName) ? vMap[varName] : ""
                out .= val
                i += 1 + StrLen(varName)
                continue
            }

            ; 3. Braced ${...}
            if (nxt = "{") {
                closePos := this._FindMatchingBrace(src, i + 1, endPos)
                if (closePos = 0) {
                    out .= "$"
                    i++
                    continue
                }
                inner := SubStr(src, i + 2, closePos - (i + 2))

                ; ${N|a,b,c|}
                if (RegExMatch(inner, "^(\d+)\|([^|]*)\|$", &cm)) {
                    idxNum := Integer(cm[1])
                    choices := StrSplit(cm[2], ",")
                    defVal := choices.Length > 0 ? choices[1] : ""
                    off := baseOffset + StrLen(out)
                    out .= defVal
                    this._RecordStop(stopsByIdx, idxNum, off, StrLen(defVal), defVal, choices)
                    i := closePos + 1
                    continue
                }

                ; ${N:default}
                if (RegExMatch(inner, "^(\d+):(.*)$", &pm)) {
                    idxNum := Integer(pm[1])
                    innerStart := i + 2 + StrLen(pm[1]) + 1
                    innerEnd := closePos - 1
                    off := baseOffset + StrLen(out)
                    subRes := this._ParseSegment(src, innerStart, innerEnd, off, vMap, stopsByIdx)
                    out .= subRes.text
                    this._RecordStop(stopsByIdx, idxNum, off, StrLen(subRes.text), subRes.text, [])
                    i := closePos + 1
                    continue
                }

                ; ${N}
                if (RegExMatch(inner, "^(\d+)$", &nm)) {
                    idxNum := Integer(nm[1])
                    this._RecordStop(stopsByIdx, idxNum, baseOffset + StrLen(out), 0, "", [])
                    i := closePos + 1
                    continue
                }

                ; ${VAR:default} or ${VAR}
                if (RegExMatch(inner, "^([A-Za-z_][A-Za-z0-9_]*)(?::(.*))?$", &vm)) {
                    varName := vm[1]
                    defVal := vm.Count >= 2 ? vm[2] : ""
                    val := (vMap.Has(varName) && vMap[varName] != "") ? vMap[varName] : defVal
                    out .= val
                    i := closePos + 1
                    continue
                }

                out .= "${" inner "}"
                i := closePos + 1
                continue
            }

            out .= "$"
            i++
        }
        return {text: out}
    }

    static _FindMatchingBrace(src, openPos, endPos) {
        depth := 0
        i := openPos
        while (i <= endPos) {
            ch := SubStr(src, i, 1)
            if (ch = "\" && i < endPos) {
                i += 2
                continue
            }
            if (ch = "{")
                depth++
            else if (ch = "}") {
                depth--
                if (depth = 0)
                    return i
            }
            i++
        }
        return 0
    }

    static _RecordStop(stopsByIdx, idxNum, offset, length, defVal, choices) {
        if !stopsByIdx.Has(idxNum) {
            stopsByIdx[idxNum] := {
                index: idxNum,
                offset: offset,
                length: length,
                default: defVal,
                choices: choices,
                mirrors: []
            }
        } else {
            stopsByIdx[idxNum].mirrors.Push({offset: offset, length: length})
        }
    }
}
