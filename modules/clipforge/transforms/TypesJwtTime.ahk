#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE - JSON->TYPES, JWT & TIME TRANSFORMS
; ============================================================

class CodeGenTransforms {
    static JsonToTypes(jsonText, lang := "ts", rootName := "Root") {
        val := Json_Parse(Trim(jsonText))
        defs := []
        seen := Map()
        this._InferType(val, rootName, defs, seen)

        out := ""
        for i, d in defs {
            out .= (i > 1 ? "`r`n`r`n" : "") this._EmitStruct(d, lang)
        }
        return out
    }

    static _InferType(val, hintName, defs, seen) {
        if (val == JSON.null || val = "") {
            if (val == JSON.null)
                return {kind: "null", nullable: true}
            return {kind: "string", nullable: false}
        }
        if (val is Integer)
            return {kind: "int", nullable: false}
        if (val is Float)
            return {kind: "float", nullable: false}
        if (val == JSON.True || val == JSON.False)
            return {kind: "bool", nullable: false}
        if (val is String)
            return {kind: "string", nullable: false}

        if (val is Array) {
            if (val.Length = 0)
                return {kind: "array", elem: {kind: "any", nullable: false}, nullable: false}
            elemType := this._InferType(val[1], hintName "Item", defs, seen)
            i := 2
            while (i <= val.Length) {
                t2 := this._InferType(val[i], hintName "Item", defs, seen)
                elemType := this._MergeTypes(elemType, t2, hintName "Item", defs, seen)
                i += 1
            }
            return {kind: "array", elem: elemType, nullable: false}
        }

        if (val is Map) {
            typeName := this._PascalCase(hintName)
            fields := []
            for k, v in val {
                ft := this._InferType(v, typeName "_" k, defs, seen)
                fields.Push({name: k, type: ft})
            }
            if !seen.Has(typeName) {
                seen[typeName] := true
                defs.Push({name: typeName, fields: fields})
            }
            return {kind: "struct", name: typeName, fields: fields, nullable: false}
        }

        return {kind: "any", nullable: false}
    }

    static _MergeTypes(t1, t2, hintName, defs, seen) {
        if (t1.kind = "null")
            return {kind: t2.kind, name: t2.HasOwnProp("name") ? t2.name : "", elem: t2.HasOwnProp("elem") ? t2.elem : "", fields: t2.HasOwnProp("fields") ? t2.fields : "", nullable: true}
        if (t2.kind = "null")
            return {kind: t1.kind, name: t1.HasOwnProp("name") ? t1.name : "", elem: t1.HasOwnProp("elem") ? t1.elem : "", fields: t1.HasOwnProp("fields") ? t1.fields : "", nullable: true}
        if (t1.kind = "int" && t2.kind = "float") || (t1.kind = "float" && t2.kind = "int")
            return {kind: "float", nullable: t1.nullable || t2.nullable}
        if (t1.kind = "struct" && t2.kind = "struct") {
            ; Merge fields; fields missing in one element become nullable
            byName := Map()
            merged := []
            for f in t1.fields
                byName[f.name] := {name: f.name, type: f.type, count: 1}
            for f in t2.fields {
                if byName.Has(f.name) {
                    byName[f.name].type := this._MergeTypes(byName[f.name].type, f.type, hintName, defs, seen)
                    byName[f.name].count += 1
                } else {
                    tClone := {kind: f.type.kind, name: f.type.HasOwnProp("name") ? f.type.name : "", elem: f.type.HasOwnProp("elem") ? f.type.elem : "", nullable: true}
                    byName[f.name] := {name: f.name, type: tClone, count: 1}
                }
            }
            for _, entry in byName {
                if (entry.count < 2)
                    entry.type.nullable := true
                merged.Push({name: entry.name, type: entry.type})
            }
            for d in defs {
                if (d.name = t1.name)
                    d.fields := merged
            }
            return {kind: "struct", name: t1.name, fields: merged, nullable: t1.nullable || t2.nullable}
        }
        if (t1.kind = t2.kind)
            return t1
        return {kind: "any", nullable: t1.nullable || t2.nullable}
    }

    static _EmitStruct(def, lang) {
        switch StrLower(lang) {
            case "py":
                out := "@dataclass`r`nclass " def.name ":"
                if (def.fields.Length = 0)
                    return out "`r`n    pass"
                for f in def.fields {
                    tStr := this._MapType(f.type, "py")
                    out .= "`r`n    " this._SnakeCase(f.name) ": " tStr
                }
                return out
            case "go":
                out := "type " def.name " struct {"
                for f in def.fields {
                    tStr := this._MapType(f.type, "go")
                    out .= '`r`n`t' this._PascalCase(f.name) ' ' tStr ' ' Chr(96) 'json:"' f.name '"' Chr(96)
                }
                return out "`r`n}"
            case "rs":
                out := "#[derive(Serialize, Deserialize)]`r`nstruct " def.name " {"
                for f in def.fields {
                    tStr := this._MapType(f.type, "rs")
                    out .= "`r`n    " this._SnakeCase(f.name) ": " tStr ","
                }
                return out "`r`n}"
            default: ; "ts"
                out := "export interface " def.name " {"
                for f in def.fields {
                    opt := f.type.nullable ? "?" : ""
                    tStr := this._MapType(f.type, "ts")
                    out .= "`r`n  " f.name opt ": " tStr ";"
                }
                return out "`r`n}"
        }
    }

    static _MapType(t, lang) {
        base := ""
        switch t.kind {
            case "string": base := (lang = "py") ? "str" : (lang = "rs") ? "String" : "string"
            case "int": base := (lang = "ts") ? "number" : (lang = "py") ? "int" : (lang = "go") ? "int64" : "i64"
            case "float": base := (lang = "ts") ? "number" : (lang = "py") ? "float" : (lang = "go") ? "float64" : "f64"
            case "bool": base := (lang = "ts") ? "boolean" : (lang = "py" || lang = "go") ? "bool" : "bool"
            case "null": base := (lang = "ts") ? "null" : (lang = "py") ? "None" : (lang = "go") ? "any" : "serde_json::Value"
            case "struct": base := t.name
            case "array":
                inner := this._MapType(t.elem, lang)
                base := (lang = "ts") ? (inner "[]") : (lang = "py") ? ("list[" inner "]") : (lang = "go") ? ("[]" inner) : ("Vec<" inner ">")
            default:
                base := (lang = "ts" || lang = "go") ? "any" : (lang = "py") ? "Any" : "serde_json::Value"
        }

        if (t.nullable && t.kind != "null") {
            if (lang = "ts")
                return base " | null"
            if (lang = "py")
                return "Optional[" base "]"
            if (lang = "go")
                return "*" base
            if (lang = "rs")
                return "Option<" base ">"
        }
        return base
    }

    static _PascalCase(s) {
        return TextTransforms.ToPascal(RegExReplace(s, "[^A-Za-z0-9]+", "_"))
    }

    static _SnakeCase(s) {
        return TextTransforms.ToSnake(RegExReplace(s, "[^A-Za-z0-9]+", "_"))
    }

    ; --------------------------------------------------------
    ; JWT DECODE (offline, no signature verification)
    ; --------------------------------------------------------
    static JwtDecode(token) {
        parts := StrSplit(Trim(token), ".")
        if (parts.Length < 2)
            throw Error("Invalid JWT format")

        hdrStr := EncodingTransforms.Base64Decode(parts[1], true)
        payStr := EncodingTransforms.Base64Decode(parts[2], true)
        hdr := Json_Parse(hdrStr)
        pay := Json_Parse(payStr)

        out := "Header:`r`n" JSON.stringify(hdr, 99, "  ") "`r`n`r`nPayload:`r`n" JSON.stringify(pay, 99, "  ")
        if (pay is Map) {
            claims := ""
            for k in ["iat", "nbf", "exp"] {
                if (pay.Has(k) && IsInteger(pay[k]))
                    claims .= "`r`n  " k ": " this.UnixSecToIso(Integer(pay[k]))
            }
            if (claims != "")
                out .= "`r`n`r`nTimestamps (UTC):" claims
        }
        out .= "`r`n`r`nSignature: NOT verified (offline decode)"
        return out
    }

    ; --------------------------------------------------------
    ; TIMESTAMP & DURATION HELPERS
    ; --------------------------------------------------------
    static UnixSecToIso(sec) {
        ts := DateAdd("19700101000000", sec, "Seconds")
        return FormatTime(ts, "yyyy-MM-ddTHH:mm:ss") "Z"
    }

    static TimestampConvert(input) {
        s := Trim(input)
        sec := 0
        if RegExMatch(s, "^\d{10}$") {
            sec := Integer(s)
        } else if RegExMatch(s, "^\d{13}$") {
            sec := Integer(s) // 1000
        } else if RegExMatch(s, "^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?", &m) {
            hh := m[4] != "" ? m[4] : "00"
            mm := m[5] != "" ? m[5] : "00"
            ss := m[6] != "" ? m[6] : "00"
            stamp := m[1] m[2] m[3] hh mm ss
            sec := DateDiff(stamp, "19700101000000", "Seconds")
        } else {
            throw Error("Unrecognized timestamp: " s)
        }

        isoUtc := this.UnixSecToIso(sec)
        nowSec := DateDiff(A_NowUTC, "19700101000000", "Seconds")
        rel := this.FormatRelative(sec - nowSec)

        return "UTC ISO  : " isoUtc "`r`nUnix (s) : " sec "`r`nUnix (ms): " (sec * 1000) "`r`nRelative : " rel
    }

    static FormatRelative(deltaSec) {
        absSec := Abs(deltaSec)
        if (absSec < 60)
            unit := absSec "s"
        else if (absSec < 3600)
            unit := (absSec // 60) "m"
        else if (absSec < 86400)
            unit := (absSec // 3600) "h"
        else
            unit := (absSec // 86400) "d"
        return (deltaSec < 0) ? (unit " ago") : ("in " unit)
    }

    static RegisterAll() {
        TransformRegistry.Register({id: "json-to-ts", title: "JSON -> TypeScript", group: "CodeGen", description: "Generate TypeScript interfaces", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" ? 0.7 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.JsonToTypes(t, "ts"), error: ""}})
        TransformRegistry.Register({id: "json-to-py", title: "JSON -> Python dataclass", group: "CodeGen", description: "Generate Python dataclasses", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" ? 0.6 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.JsonToTypes(t, "py"), error: ""}})
        TransformRegistry.Register({id: "json-to-go", title: "JSON -> Go struct", group: "CodeGen", description: "Generate Go structs with json tags", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" ? 0.6 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.JsonToTypes(t, "go"), error: ""}})
        TransformRegistry.Register({id: "json-to-rs", title: "JSON -> Rust struct", group: "CodeGen", description: "Generate Rust serde structs", accepts: (t) => SubStr(Trim(t), 1, 1) = "{" ? 0.6 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.JsonToTypes(t, "rs"), error: ""}})
        TransformRegistry.Register({id: "jwt-decode", title: "JWT Decode", group: "JWT", description: "Decode JWT header/payload (no sig verify)", accepts: (t) => RegExMatch(Trim(t), "^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*$") ? 0.95 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.JwtDecode(t), error: ""}})
        TransformRegistry.Register({id: "time-convert", title: "Timestamp Convert", group: "Time", description: "Convert Unix s/ms or ISO timestamp", accepts: (t) => RegExMatch(Trim(t), "^(\d{10}|\d{13}|\d{4}-\d{2}-\d{2})") ? 0.9 : 0.0, run: (t, o := "") => {text: CodeGenTransforms.TimestampConvert(t), error: ""}})
    }
}
