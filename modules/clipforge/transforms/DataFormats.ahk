#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE - JSON, YAML, CSV, TABLE & JSONL TRANSFORMS
; ============================================================

class DataTransforms {
    static JsonPrettify(text) {
        obj := Json_Parse(Trim(text))
        return JSON.stringify(obj, 99, "  ")
    }

    static JsonMinify(text) {
        obj := Json_Parse(Trim(text))
        return JSON.stringify(obj)
    }

    static JsonSortKeys(text) {
        ; AHK v2 Map keys are sorted deterministically
        obj := Json_Parse(Trim(text))
        return JSON.stringify(obj, 99, "  ")
    }

    static JsonlToJson(text) {
        arr := []
        for _, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t != "")
                arr.Push(Json_Parse(t))
        }
        return JSON.stringify(arr, 99, "  ")
    }

    static JsonToJsonl(text) {
        arr := Json_Parse(Trim(text))
        if !(arr is Array)
            throw Error("Expected a JSON array")
        out := ""
        for i, item in arr
            out .= (i > 1 ? "`r`n" : "") JSON.stringify(item)
        return out
    }

    static JsonPath(text, pathExpr := "$") {
        val := Json_Parse(Trim(text))
        p := Trim(pathExpr)
        if (SubStr(p, 1, 1) = "$")
            p := SubStr(p, 2)
        p := LTrim(p, ".")
        if (p = "")
            return IsObject(val) ? JSON.stringify(val, 99, "  ") : String(val)

        pos := 1
        len := StrLen(p)
        while (pos <= len) {
            if (SubStr(p, pos, 1) = ".") {
                pos += 1
                continue
            }
            if (SubStr(p, pos, 1) = "[") {
                endB := InStr(p, "]", , pos + 1)
                if (!endB)
                    throw Error("Unclosed '[' in JSONPath")
                idxStr := Trim(SubStr(p, pos + 1, endB - pos - 1), ' "`'')
                if (val is Array && IsInteger(idxStr)) {
                    idx := Integer(idxStr) + 1 ; 0-based JSONPath -> 1-based AHK
                    if (idx < 1 || idx > val.Length)
                        throw Error("Index out of bounds: " idxStr)
                    val := val[idx]
                } else if (val is Map && val.Has(idxStr)) {
                    val := val[idxStr]
                } else {
                    throw Error("Key/index not found: " idxStr)
                }
                pos := endB + 1
            } else {
                nextDot := InStr(p, ".", , pos)
                nextBrk := InStr(p, "[", , pos)
                endPos := len + 1
                if (nextDot && nextDot < endPos)
                    endPos := nextDot
                if (nextBrk && nextBrk < endPos)
                    endPos := nextBrk
                key := SubStr(p, pos, endPos - pos)
                if !(val is Map) || !val.Has(key)
                    throw Error("Key not found: " key)
                val := val[key]
                pos := endPos
            }
        }
        return IsObject(val) ? JSON.stringify(val, 99, "  ") : String(val)
    }

    static JsonToYaml(text) {
        val := Json_Parse(Trim(text))
        return this._EmitYaml(val, 0)
    }

    static _EmitYaml(val, indent) {
        pad := ""
        loop indent
            pad .= "  "

        if (val is Map) {
            if (val.Count = 0)
                return "{}"
            out := ""
            i := 0
            for k, v in val {
                i += 1
                out .= (i > 1 ? "`n" : "") pad k ":"
                if (v is Map || v is Array) {
                    if ((v is Map && v.Count = 0) || (v is Array && v.Length = 0))
                        out .= " " (v is Map ? "{}" : "[]")
                    else
                        out .= "`n" this._EmitYaml(v, indent + 1)
                } else {
                    out .= " " this._YamlScalar(v)
                }
            }
            return out
        }

        if (val is Array) {
            if (val.Length = 0)
                return "[]"
            out := ""
            for i, v in val {
                out .= (i > 1 ? "`n" : "") pad "- "
                if (v is Map || v is Array) {
                    sub := this._EmitYaml(v, indent + 1)
                    out .= "`n" sub
                } else {
                    out .= this._YamlScalar(v)
                }
            }
            return out
        }

        return this._YamlScalar(val)
    }

    static _YamlScalar(v) {
        if (v = "")
            return '""'
        if (v is Integer || v is Float)
            return String(v)
        s := String(v)
        if RegExMatch(s, '[:#\[\]{}&*!|>`'"%@``\n]') || s = "true" || s = "false" || s = "null"
            return JSON.stringify(s)
        return s
    }

    ; Restricted YAML subset -> JSON (supports nested maps, lists, scalars)
    static YamlToJson(text) {
        lines := []
        for _, raw in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            clean := RegExReplace(raw, "\s+#.*$", "")
            if (Trim(clean) = "" || SubStr(Trim(clean), 1, 1) = "#")
                continue
            lines.Push({indent: StrLen(clean) - StrLen(LTrim(clean, " ")), text: Trim(clean)})
        }
        if (lines.Length = 0)
            throw Error("Empty YAML input")
        idx := 1
        obj := this._ParseYamlBlock(lines, &idx, lines[1].indent)
        return JSON.stringify(obj, 99, "  ")
    }

    static _ParseYamlBlock(lines, &idx, baseIndent) {
        if (idx > lines.Length)
            return ""
        isList := SubStr(lines[idx].text, 1, 2) = "- " || lines[idx].text = "-"
        if (isList) {
            arr := []
            while (idx <= lines.Length && lines[idx].indent = baseIndent && (SubStr(lines[idx].text, 1, 2) = "- " || lines[idx].text = "-")) {
                itemText := Trim(SubStr(lines[idx].text, 2))
                idx += 1
                if (itemText != "") {
                    arr.Push(this._ParseYamlScalar(itemText))
                } else if (idx <= lines.Length && lines[idx].indent > baseIndent) {
                    arr.Push(this._ParseYamlBlock(lines, &idx, lines[idx].indent))
                } else {
                    arr.Push("")
                }
            }
            return arr
        }

        m := Map()
        while (idx <= lines.Length && lines[idx].indent = baseIndent) {
            ln := lines[idx].text
            if !RegExMatch(ln, "^([^:]+):(.*)$", &km)
                throw Error("Invalid YAML line: " ln)
            key := Trim(km[1], ' "`'')
            valStr := Trim(km[2])
            idx += 1
            if (valStr != "") {
                m[key] := this._ParseYamlScalar(valStr)
            } else if (idx <= lines.Length && lines[idx].indent > baseIndent) {
                m[key] := this._ParseYamlBlock(lines, &idx, lines[idx].indent)
            } else {
                m[key] := ""
            }
        }
        return m
    }

    static _ParseYamlScalar(s) {
        if (s = "true")
            return true
        if (s = "false")
            return false
        if (s = "null" || s = "~")
            return ""
        if IsInteger(s)
            return Integer(s)
        if IsFloat(s)
            return Float(s)
        return Trim(s, ' "`'')
    }

    ; RFC 4180 CSV parser -> JSON array of objects
    static CsvToJson(text) {
        rows := this.ParseCsv(text)
        if (rows.Length < 1)
            throw Error("Empty CSV")
        headers := rows[1]
        arr := []
        i := 2
        while (i <= rows.Length) {
            row := rows[i]
            obj := Map()
            for colIdx, h in headers
                obj[h] := (colIdx <= row.Length) ? row[colIdx] : ""
            arr.Push(obj)
            i += 1
        }
        return JSON.stringify(arr, 99, "  ")
    }

    static JsonToCsv(text) {
        arr := Json_Parse(Trim(text))
        if !(arr is Array) || arr.Length = 0
            throw Error("Expected non-empty JSON array of objects")
        headers := []
        seen := Map()
        for item in arr {
            if (item is Map) {
                for k, _ in item {
                    if !seen.Has(k) {
                        seen[k] := true
                        headers.Push(k)
                    }
                }
            }
        }
        out := this._CsvRow(headers)
        for item in arr {
            vals := []
            for h in headers
                vals.Push((item is Map && item.Has(h)) ? String(item[h]) : "")
            out .= "`r`n" this._CsvRow(vals)
        }
        return out
    }

    static TableToCsv(text) {
        rows := []
        for _, raw in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            t := Trim(raw)
            if (t = "" || RegExMatch(t, "^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)+\|?$"))
                continue
            t := Trim(t, "|")
            cells := []
            for _, c in StrSplit(t, "|")
                cells.Push(Trim(c))
            rows.Push(this._CsvRow(cells))
        }
        if (rows.Length = 0)
            throw Error("No table rows found")
        out := ""
        for i, r in rows
            out .= (i > 1 ? "`r`n" : "") r
        return out
    }

    static ParseCsv(text) {
        rows := []
        row := []
        field := ""
        inQuotes := false
        norm := StrReplace(text, "`r`n", "`n")
        len := StrLen(norm)
        i := 1
        while (i <= len) {
            ch := SubStr(norm, i, 1)
            if (inQuotes) {
                if (ch = '"') {
                    if (i < len && SubStr(norm, i + 1, 1) = '"') {
                        field .= '"'
                        i += 2
                        continue
                    }
                    inQuotes := false
                } else {
                    field .= ch
                }
            } else {
                if (ch = '"') {
                    inQuotes := true
                } else if (ch = ",") {
                    row.Push(field)
                    field := ""
                } else if (ch = "`n") {
                    row.Push(field)
                    rows.Push(row)
                    row := []
                    field := ""
                } else {
                    field .= ch
                }
            }
            i += 1
        }
        if (field != "" || row.Length > 0) {
            row.Push(field)
            rows.Push(row)
        }
        return rows
    }

    static _CsvRow(fields) {
        out := ""
        for i, f in fields {
            s := String(f)
            if (InStr(s, ",") || InStr(s, '"') || InStr(s, "`n") || InStr(s, "`r"))
                s := '"' StrReplace(s, '"', '""') '"'
            out .= (i > 1 ? "," : "") s
        }
        return out
    }

    static RegisterAll() {
        TransformRegistry.Register({id: "json-pretty", title: "JSON Prettify", group: "JSON", description: "Format JSON with 2-space indent", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" || SubStr(Trim(t), 1, 1) = "[" ? 0.9 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonPrettify(t), error: ""}})
        TransformRegistry.Register({id: "json-minify", title: "JSON Minify", group: "JSON", description: "Compact JSON to one line", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" || SubStr(Trim(t), 1, 1) = "[" ? 0.7 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonMinify(t), error: ""}})
        TransformRegistry.Register({id: "json-to-yaml", title: "JSON -> YAML", group: "JSON", description: "Convert JSON to YAML", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" || SubStr(Trim(t), 1, 1) = "[" ? 0.6 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonToYaml(t), error: ""}})
        TransformRegistry.Register({id: "yaml-to-json", title: "YAML -> JSON", group: "YAML", description: "Convert restricted YAML to JSON", accepts: (t) => InStr(t, ":") ? 0.5 : 0.0, run: (t, o := "") => {text: DataTransforms.YamlToJson(t), error: ""}})
        TransformRegistry.Register({id: "csv-to-json", title: "CSV -> JSON", group: "CSV", description: "Convert RFC 4180 CSV to JSON array", accepts: (t) => InStr(t, ",") ? 0.5 : 0.0, run: (t, o := "") => {text: DataTransforms.CsvToJson(t), error: ""}})
        TransformRegistry.Register({id: "json-to-csv", title: "JSON -> CSV", group: "JSON", description: "Convert JSON array of objects to CSV", accepts: (t) => SubStr(Trim(t), 1, 1) = "[" ? 0.5 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonToCsv(t), error: ""}})
        TransformRegistry.Register({id: "table-to-csv", title: "Markdown Table -> CSV", group: "CSV", description: "Convert Markdown table to CSV", accepts: (t) => InStr(t, "|") ? 0.6 : 0.0, run: (t, o := "") => {text: DataTransforms.TableToCsv(t), error: ""}})
        TransformRegistry.Register({id: "jsonl-to-json", title: "JSONL -> JSON Array", group: "JSON", description: "Convert JSON lines to JSON array", accepts: (t) => InStr(t, "`n") ? 0.4 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonlToJson(t), error: ""}})
        TransformRegistry.Register({id: "json-to-jsonl", title: "JSON Array -> JSONL", group: "JSON", description: "Convert JSON array to JSON lines", accepts: (t) => SubStr(Trim(t), 1, 1) = "[" ? 0.4 : 0.0, run: (t, o := "") => {text: DataTransforms.JsonToJsonl(t), error: ""}})
    }
}
