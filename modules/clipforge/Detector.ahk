#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE DETECTION LAYER
; ============================================================
; Cheap, deterministic classifier returning sorted
; Array of {kind, confidence} (0.0..1.0).
; ============================================================

class Detector {
    static MAX_SAMPLE_CHARS := 16384

    static Classify(text) {
        results := []
        if (text = "")
            return results

        sample := StrLen(text) > this.MAX_SAMPLE_CHARS ? SubStr(text, 1, this.MAX_SAMPLE_CHARS) : text
        trimmed := Trim(sample)
        if (trimmed = "")
            return results

        ; 1. Strict JSON check
        firstCh := SubStr(trimmed, 1, 1)
        if (firstCh = "{" || firstCh = "[") {
            try {
                Json_Parse(trimmed)
                results.Push({kind: "json", confidence: 0.99})
            }
        }

        ; 2. JWT (3 base64url segments, header decodes to JSON with "alg")
        if RegExMatch(trimmed, "^([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]*)$", &jm) {
            hdrJson := this._DecodeBase64UrlToText(jm[1])
            if (hdrJson != "" && InStr(hdrJson, '"alg"'))
                results.Push({kind: "jwt", confidence: 0.98})
        }

        ; 3. Unix timestamp (10 or 13 digits in 2000..2100 range)
        if RegExMatch(trimmed, "^(\d{10}|\d{13})$") {
            n := Number(trimmed)
            if ((StrLen(trimmed) = 10 && n >= 946684800 && n <= 4102444800)
                || (StrLen(trimmed) = 13 && n >= 946684800000 && n <= 4102444800000)) {
                results.Push({kind: "unix-timestamp", confidence: 0.95})
            }
        }

        ; 4. ISO-8601 date/time
        if RegExMatch(trimmed, "^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?)?$")
            results.Push({kind: "iso-date", confidence: 0.95})

        ; 5. URL & URL-encoded
        if RegExMatch(trimmed, "i)^https?://[^\s]+$")
            results.Push({kind: "url", confidence: 0.95})
        if (InStr(trimmed, "%") && RegExMatch(trimmed, "^(?:[^\s]|%[0-9A-Fa-f]{2})+$") && RegExMatch(trimmed, "%[0-9A-Fa-f]{2}"))
            results.Push({kind: "url-encoded", confidence: 0.80})

        ; 6. Hex string
        if RegExMatch(trimmed, "^(?:0x)?[0-9A-Fa-f]{8,}$") && Mod(StrLen(RegExReplace(trimmed, "^0x", "")), 2) = 0
            results.Push({kind: "hex", confidence: 0.82})

        ; 7. Base64 / Base64URL (only if not JWT)
        if RegExMatch(trimmed, "^[A-Za-z0-9+/]{8,}={0,2}$") && Mod(StrLen(trimmed), 4) = 0 {
            if (this._IsMostlyPrintable(this._DecodeBase64ToText(trimmed)))
                results.Push({kind: "base64", confidence: 0.86})
        } else if RegExMatch(trimmed, "^[A-Za-z0-9_-]{8,}={0,2}$") && !InStr(trimmed, ".") {
            if (this._IsMostlyPrintable(this._DecodeBase64UrlToText(trimmed)))
                results.Push({kind: "base64url", confidence: 0.84})
        }

        ; Line-based checks
        lines := this._NonEmptyLines(trimmed)
        if (lines.Length >= 1) {
            ; 8. UUID list
            allUuid := true
            for ln in lines {
                if !RegExMatch(ln, "i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$") {
                    allUuid := false
                    break
                }
            }
            if (allUuid)
                results.Push({kind: "uuid-list", confidence: 0.96})

            ; 9. Email list
            allEmail := true
            for ln in lines {
                if !RegExMatch(ln, "^[^\s@]+@[^\s@]+\.[^\s@]+$") {
                    allEmail := false
                    break
                }
            }
            if (allEmail)
                results.Push({kind: "email-list", confidence: 0.94})
        }

        if (lines.Length >= 2) {
            ; 10. JSONL
            if (!this._HasKind(results, "json")) {
                allJsonLines := true
                for ln in lines {
                    fc := SubStr(ln, 1, 1)
                    if (fc != "{" && fc != "[") {
                        allJsonLines := false
                        break
                    }
                    try Json_Parse(ln)
                    catch {
                        allJsonLines := false
                        break
                    }
                }
                if (allJsonLines)
                    results.Push({kind: "jsonl", confidence: 0.95})
            }

            ; 11. Markdown table
            if (InStr(lines[1], "|") && RegExMatch(lines[2], "^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)+\|?$"))
                results.Push({kind: "markdown-table", confidence: 0.92})

            ; 12. CSV / TSV
            if (!this._HasKind(results, "json") && !this._HasKind(results, "jsonl")) {
                if (this._HasConsistentDelimiter(lines, "`t"))
                    results.Push({kind: "tsv", confidence: 0.85})
                else if (this._HasConsistentDelimiter(lines, ","))
                    results.Push({kind: "csv", confidence: 0.83})
            }
        }

        ; 13. XML / HTML
        if (SubStr(trimmed, 1, 1) = "<" && RegExMatch(trimmed, "<[A-Za-z][^>]*>")) {
            if RegExMatch(trimmed, "i)<(!DOCTYPE\s+html|html|head|body|div|span|p)\b")
                results.Push({kind: "html", confidence: 0.88})
            else
                results.Push({kind: "xml", confidence: 0.88})
        }

        ; 14. SQL
        if RegExMatch(trimmed, "i)^\s*(SELECT|INSERT\s+INTO|UPDATE|DELETE\s+FROM|CREATE\s+TABLE|WITH)\b")
            results.Push({kind: "sql", confidence: 0.85})

        ; 15. Stack trace (JS / Python / Java / .NET)
        if (RegExMatch(trimmed, "m)^\s*at\s+.+\(.+:\d+:\d+\)")
            || RegExMatch(trimmed, "m)^Traceback \(most recent call last\):")
            || RegExMatch(trimmed, "m)^\s*at\s+[A-Za-z0-9_.$]+\([A-Za-z0-9_]+\.java:\d+\)")
            || RegExMatch(trimmed, "m)^\s*at\s+.+\s+in\s+.+:line\s+\d+")) {
            results.Push({kind: "stack-trace", confidence: 0.90})
        }

        ; 16. YAML (key: value lines, not JSON)
        if (!this._HasKind(results, "json") && lines.Length >= 2) {
            kvCount := 0
            for ln in lines {
                if RegExMatch(ln, "^[A-Za-z0-9_.-]+\s*:\s*.+$") || RegExMatch(ln, "^[A-Za-z0-9_.-]+\s*:\s*$")
                    kvCount += 1
            }
            if (kvCount >= 2 && kvCount >= (lines.Length // 2))
                results.Push({kind: "yaml", confidence: 0.72})
        }

        ; 17. Plain lines fallback
        if (lines.Length >= 2)
            results.Push({kind: "plain-lines", confidence: 0.25})
        else
            results.Push({kind: "plain-lines", confidence: 0.10})

        ; Sort descending by confidence
        i := 2
        while (i <= results.Length) {
            cur := results[i]
            j := i - 1
            while (j >= 1 && results[j].confidence < cur.confidence) {
                results[j + 1] := results[j]
                j -= 1
            }
            results[j + 1] := cur
            i += 1
        }

        return results
    }

    static TopKind(text) {
        res := this.Classify(text)
        return res.Length > 0 ? res[1].kind : ""
    }

    static _HasKind(results, kind) {
        for r in results {
            if (r.kind = kind)
                return true
        }
        return false
    }

    static _NonEmptyLines(text) {
        out := []
        for _, ln in StrSplit(StrReplace(text, "`r`n", "`n"), "`n") {
            t := Trim(ln)
            if (t != "")
                out.Push(t)
        }
        return out
    }

    static _HasConsistentDelimiter(lines, delim) {
        firstCols := StrSplit(lines[1], delim).Length
        if (firstCols < 2)
            return false
        limit := Min(lines.Length, 10)
        loop limit {
            if (StrSplit(lines[A_Index], delim).Length != firstCols)
                return false
        }
        return true
    }

    static _DecodeBase64UrlToText(b64url) {
        s := StrReplace(StrReplace(b64url, "-", "+"), "_", "/")
        while Mod(StrLen(s), 4) != 0
            s .= "="
        return this._DecodeBase64ToText(s)
    }

    static _DecodeBase64ToText(b64) {
        if (b64 = "")
            return ""
        byteLen := 0
        if !DllCall("crypt32\CryptStringToBinaryW", "wstr", b64, "uint", 0, "uint", 1, "ptr", 0, "uint*", &byteLen, "ptr", 0, "ptr", 0, "int")
            return ""
        if (byteLen <= 0 || byteLen > 16384)
            return ""
        buf := Buffer(byteLen, 0)
        if !DllCall("crypt32\CryptStringToBinaryW", "wstr", b64, "uint", 0, "uint", 1, "ptr", buf.Ptr, "uint*", &byteLen, "ptr", 0, "ptr", 0, "int")
            return ""
        return StrGet(buf.Ptr, byteLen, "UTF-8")
    }

    static _IsMostlyPrintable(text) {
        if (text = "")
            return false
        printable := 0
        total := StrLen(text)
        loop total {
            code := Ord(SubStr(text, A_Index, 1))
            if (code = 9 || code = 10 || code = 13 || (code >= 32 && code <= 126) || code >= 160)
                printable += 1
        }
        return (printable / total) >= 0.85
    }
}
