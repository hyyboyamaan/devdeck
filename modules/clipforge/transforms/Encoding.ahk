#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE - ENCODING & HASH TRANSFORMS
; ============================================================

class EncodingTransforms {
    static Base64Encode(text, urlSafe := false) {
        if (text = "")
            return ""
        byteLen := StrPut(text, "UTF-8") - 1
        if (byteLen <= 0)
            return ""
        buf := Buffer(byteLen, 0)
        StrPut(text, buf, "UTF-8")

        outChars := 0
        flags := 0x40000001 ; CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF
        if !DllCall("crypt32\CryptBinaryToStringW", "ptr", buf.Ptr, "uint", byteLen, "uint", flags, "ptr", 0, "uint*", &outChars, "int")
            return ""
        outBuf := Buffer(outChars * 2, 0)
        if !DllCall("crypt32\CryptBinaryToStringW", "ptr", buf.Ptr, "uint", byteLen, "uint", flags, "ptr", outBuf.Ptr, "uint*", &outChars, "int")
            return ""
        res := StrGet(outBuf.Ptr, outChars, "UTF-16")
        if (urlSafe) {
            res := StrReplace(StrReplace(res, "+", "-"), "/", "_")
            res := RTrim(res, "=")
        }
        return res
    }

    static Base64Decode(b64, urlSafe := false) {
        s := Trim(b64)
        if (s = "")
            return ""
        if (urlSafe || InStr(s, "-") || InStr(s, "_")) {
            s := StrReplace(StrReplace(s, "-", "+"), "_", "/")
            while Mod(StrLen(s), 4) != 0
                s .= "="
        }
        byteLen := 0
        if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", 0, "uint*", &byteLen, "ptr", 0, "ptr", 0, "int")
            throw Error("Invalid Base64 input")
        if (byteLen <= 0)
            return ""
        buf := Buffer(byteLen, 0)
        if !DllCall("crypt32\CryptStringToBinaryW", "wstr", s, "uint", 0, "uint", 1, "ptr", buf.Ptr, "uint*", &byteLen, "ptr", 0, "ptr", 0, "int")
            throw Error("Invalid Base64 input")
        return StrGet(buf.Ptr, byteLen, "UTF-8")
    }

    static UrlEncode(text) {
        if (text = "")
            return ""
        byteLen := StrPut(text, "UTF-8") - 1
        buf := Buffer(byteLen, 0)
        StrPut(text, buf, "UTF-8")
        out := ""
        loop byteLen {
            b := NumGet(buf, A_Index - 1, "uchar")
            if ((b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || b = 0x2D || b = 0x5F || b = 0x2E || b = 0x7E)
                out .= Chr(b)
            else
                out .= "%" Format("{:02X}", b)
        }
        return out
    }

    static UrlDecode(text) {
        if (text = "")
            return ""
        s := StrReplace(text, "+", " ")
        bytes := Buffer(StrLen(s) + 1, 0)
        idx := 0
        i := 1
        len := StrLen(s)
        while (i <= len) {
            ch := SubStr(s, i, 1)
            if (ch = "%" && i + 2 <= len && RegExMatch(SubStr(s, i + 1, 2), "^[0-9A-Fa-f]{2}$")) {
                NumPut("uchar", Integer("0x" SubStr(s, i + 1, 2)), bytes, idx)
                idx += 1
                i += 3
            } else {
                cLen := StrPut(ch, "UTF-8") - 1
                tmp := Buffer(cLen + 1, 0)
                StrPut(ch, tmp, "UTF-8")
                loop cLen {
                    NumPut("uchar", NumGet(tmp, A_Index - 1, "uchar"), bytes, idx)
                    idx += 1
                }
                i += 1
            }
        }
        return idx > 0 ? StrGet(bytes.Ptr, idx, "UTF-8") : ""
    }

    static HtmlEncode(text) {
        s := StrReplace(text, "&", "&amp;")
        s := StrReplace(s, "<", "&lt;")
        s := StrReplace(s, ">", "&gt;")
        s := StrReplace(s, '"', "&quot;")
        s := StrReplace(s, "'", "&#39;")
        return s
    }

    static HtmlDecode(text) {
        s := StrReplace(text, "&lt;", "<")
        s := StrReplace(s, "&gt;", ">")
        s := StrReplace(s, "&quot;", '"')
        s := StrReplace(s, "&#39;", "'")
        s := StrReplace(s, "&apos;", "'")
        s := StrReplace(s, "&amp;", "&")
        return s
    }

    static JsonEscape(text) {
        s := Json_Stringify(text)
        return (StrLen(s) >= 2) ? SubStr(s, 2, -1) : s
    }

    static JsonUnescape(text) {
        return String(Json_Parse('"' text '"'))
    }

    static RegexEscape(text) {
        return RegExReplace(text, "([\\.*?+[\](){}^$|])", "\$1")
    }

    static Hash(text, alg := "SHA256") {
        algUpper := StrUpper(alg)
        hAlg := 0
        hHash := 0
        status := DllCall("bcrypt\BCryptOpenAlgorithmProvider", "ptr*", &hAlg, "wstr", algUpper, "ptr", 0, "uint", 0, "int")
        if (status != 0 || !hAlg)
            throw Error("BCryptOpenAlgorithmProvider failed for " algUpper)

        try {
            hashLen := 0
            cbData := 0
            DllCall("bcrypt\BCryptGetProperty", "ptr", hAlg, "wstr", "HashDigestLength", "uint*", &hashLen, "uint", 4, "uint*", &cbData, "uint", 0, "int")
            if (hashLen <= 0)
                throw Error("Invalid hash length")

            status := DllCall("bcrypt\BCryptCreateHash", "ptr", hAlg, "ptr*", &hHash, "ptr", 0, "uint", 0, "ptr", 0, "uint", 0, "uint", 0, "int")
            if (status != 0 || !hHash)
                throw Error("BCryptCreateHash failed")

            try {
                byteLen := StrPut(text, "UTF-8") - 1
                if (byteLen > 0) {
                    inBuf := Buffer(byteLen, 0)
                    StrPut(text, inBuf, "UTF-8")
                    DllCall("bcrypt\BCryptHashData", "ptr", hHash, "ptr", inBuf.Ptr, "uint", byteLen, "uint", 0, "int")
                } else {
                    DllCall("bcrypt\BCryptHashData", "ptr", hHash, "ptr", 0, "uint", 0, "uint", 0, "int")
                }

                outBuf := Buffer(hashLen, 0)
                DllCall("bcrypt\BCryptFinishHash", "ptr", hHash, "ptr", outBuf.Ptr, "uint", hashLen, "uint", 0, "int")

                hex := ""
                loop hashLen
                    hex .= Format("{:02x}", NumGet(outBuf, A_Index - 1, "uchar"))
                return hex
            } finally {
                DllCall("bcrypt\BCryptDestroyHash", "ptr", hHash)
            }
        } finally {
            DllCall("bcrypt\BCryptCloseAlgorithmProvider", "ptr", hAlg, "uint", 0)
        }
    }

    static RegisterAll() {
        TransformRegistry.Register({id: "b64-encode", title: "Base64 Encode", group: "Encoding", description: "UTF-8 Base64 encode", accepts: (t) => 0.4, run: (t, o := "") => {text: EncodingTransforms.Base64Encode(t, false), error: ""}})
        TransformRegistry.Register({id: "b64-decode", title: "Base64 Decode", group: "Encoding", description: "UTF-8 Base64 decode", accepts: (t) => RegExMatch(Trim(t), "^[A-Za-z0-9+/_-]{4,}={0,2}$") ? 0.8 : 0.1, run: (t, o := "") => {text: EncodingTransforms.Base64Decode(t), error: ""}})
        TransformRegistry.Register({id: "b64url-encode", title: "Base64URL Encode", group: "Encoding", description: "URL-safe Base64 encode", accepts: (t) => 0.3, run: (t, o := "") => {text: EncodingTransforms.Base64Encode(t, true), error: ""}})
        TransformRegistry.Register({id: "url-encode", title: "URL Encode", group: "Encoding", description: "Percent-encode text", accepts: (t) => 0.3, run: (t, o := "") => {text: EncodingTransforms.UrlEncode(t), error: ""}})
        TransformRegistry.Register({id: "url-decode", title: "URL Decode", group: "Encoding", description: "Decode percent-encoded text", accepts: (t) => InStr(t, "%") ? 0.7 : 0.1, run: (t, o := "") => {text: EncodingTransforms.UrlDecode(t), error: ""}})
        TransformRegistry.Register({id: "html-encode", title: "HTML Encode", group: "Encoding", description: "Escape HTML entities", accepts: (t) => InStr(t, "<") || InStr(t, "&") ? 0.6 : 0.2, run: (t, o := "") => {text: EncodingTransforms.HtmlEncode(t), error: ""}})
        TransformRegistry.Register({id: "html-decode", title: "HTML Decode", group: "Encoding", description: "Unescape HTML entities", accepts: (t) => InStr(t, "&") ? 0.6 : 0.1, run: (t, o := "") => {text: EncodingTransforms.HtmlDecode(t), error: ""}})
        TransformRegistry.Register({id: "json-escape", title: "JSON String Escape", group: "Encoding", description: "Escape string for JSON", accepts: (t) => 0.2, run: (t, o := "") => {text: EncodingTransforms.JsonEscape(t), error: ""}})
        TransformRegistry.Register({id: "json-unescape", title: "JSON String Unescape", group: "Encoding", description: "Unescape JSON string", accepts: (t) => InStr(t, "\") ? 0.5 : 0.1, run: (t, o := "") => {text: EncodingTransforms.JsonUnescape(t), error: ""}})
        TransformRegistry.Register({id: "regex-escape", title: "Regex Escape", group: "Encoding", description: "Escape regex metacharacters", accepts: (t) => 0.2, run: (t, o := "") => {text: EncodingTransforms.RegexEscape(t), error: ""}})
        for alg in ["MD5", "SHA1", "SHA256", "SHA512"] {
            a := alg
            TransformRegistry.Register({id: "hash-" StrLower(a), title: a " Hash", group: "Hash", description: "Compute " a " hex digest", accepts: (t) => 0.25, run: ((algName) => (t, o := "") => {text: EncodingTransforms.Hash(t, algName), error: ""})(a)})
        }
    }
}
