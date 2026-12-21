#Requires AutoHotkey v2.0

; ============================================================
; P6-03 DOCPEEK MODULE TESTS
; ============================================================

Test_P6_03_DocPeekModule() {
    ; Code block extraction (fenced markdown & HTML <pre>)
    f := Chr(96) Chr(96) Chr(96)
    md := "Example:`n" f "js`nconsole.log('hi');`n" f
    Assert.Equal("console.log('hi');", DocPeekModule.ExtractFirstCodeBlock(md))

    html := "<p>Use:</p><pre><code>await asyncio.gather(a, b)</code></pre>"
    Assert.Equal("await asyncio.gather(a, b)", DocPeekModule.ExtractFirstCodeBlock(html))

    ; Remember last source per language
    DocPeekModule.RememberSource("python", "devdocs")
    Assert.Equal("devdocs", DocPeekModule.LastSourceForLanguage("python"))

    ; BuildItems smoke check
    mod := DocPeekModule()
    ctx := Context()
    ctx.language := "python"
    results := [
        {title: "asyncio.gather [python~3.12]", url: "https://devdocs.io/python~3.12/gather", localPath: "", source: "devdocs", snippet: html, rank: 100}
    ]
    items := mod.BuildItems(results, ctx)
    Assert.Equal(1, items.Length)
    Assert.Equal(5, items[1].actions.Length, "DocPeek item should expose 5 actions (open, preview, copy url, copy code, insert)")
    Assert.True(InStr(items[1].subtitle, "[preferred]") > 0, "Preferred source per language should be indicated")
}

Test("P6-03: DocPeek code block extraction, preferred source & actions", Test_P6_03_DocPeekModule)
