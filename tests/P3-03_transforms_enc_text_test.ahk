#Requires AutoHotkey v2.0

; ============================================================
; P3-03 Encoding & Text Transforms Tests
; ============================================================

#Include "..\modules\clipforge\transforms\Encoding.ahk"
#Include "..\modules\clipforge\transforms\TextOps.ahk"

Test_P303_EncodingAndHashes() {
    ; Base64 + Unicode roundtrip
    u := "Hello 😀 中文"
    b64 := EncodingTransforms.Base64Encode(u)
    Assert.Equal(u, EncodingTransforms.Base64Decode(b64), "Base64 Unicode roundtrip")
    Assert.Equal("", EncodingTransforms.Base64Encode(""), "Base64 empty input")

    ; URL & HTML
    Assert.Equal("a%20b%26c", EncodingTransforms.UrlEncode("a b&c"), "URL encode")
    Assert.Equal("a b&c", EncodingTransforms.UrlDecode("a%20b%26c"), "URL decode")
    Assert.Equal("&lt;div&gt;", EncodingTransforms.HtmlEncode("<div>"), "HTML encode")
    Assert.Equal("<div>", EncodingTransforms.HtmlDecode("&lt;div&gt;"), "HTML decode")

    ; Known hash vectors for "abc"
    Assert.Equal("900150983cd24fb0d6963f7d28e17f72", EncodingTransforms.Hash("abc", "MD5"), "MD5('abc') vector")
    Assert.Equal("a9993e364706816aba3e25717850c26c9cd0d89d", EncodingTransforms.Hash("abc", "SHA1"), "SHA1('abc') vector")
    Assert.Equal("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", EncodingTransforms.Hash("abc", "SHA256"), "SHA256('abc') vector")
    Assert.Equal("ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f", EncodingTransforms.Hash("abc", "SHA512"), "SHA512('abc') vector")
}

Test_P303_CaseLineAndExtract() {
    Assert.Equal("myVarName", TextTransforms.ToCamel("my_var-name"), "camelCase")
    Assert.Equal("MyVarName", TextTransforms.ToPascal("my_var-name"), "PascalCase")
    Assert.Equal("my_var_name", TextTransforms.ToSnake("myVarName"), "snake_case")
    Assert.Equal("my-var-name", TextTransforms.ToKebab("myVarName"), "kebab-case")
    Assert.Equal("MY_VAR_NAME", TextTransforms.ToConstant("myVarName"), "CONSTANT_CASE")

    Assert.Equal("a`r`nb`r`nc", TextTransforms.DedupeLines("a`nb`na`nc"), "DedupeLines")
    Assert.Equal("c`r`nb`r`na", TextTransforms.ReverseLines("a`nb`nc"), "ReverseLines")
    Assert.Equal("2`r`n10", TextTransforms.SortLines("10`n2", true), "Numeric sort")

    sample := "Contact a@b.com or https://devdeck.dev from 10.0.0.1"
    Assert.Equal("a@b.com", TextTransforms.ExtractMatches(sample, "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"), "Extract email")
    Assert.Equal("https://devdeck.dev", TextTransforms.ExtractMatches(sample, "https?://[^\s<>`"]+"), "Extract URL")
    Assert.Equal("10.0.0.1", TextTransforms.ExtractMatches(sample, "\b(?:\d{1,3}\.){3}\d{1,3}\b"), "Extract IP")
}

Test("P3-03 Encoding & BCrypt hash vectors", Test_P303_EncodingAndHashes)
Test("P3-03 Case, line ops & extract", Test_P303_CaseLineAndExtract)
