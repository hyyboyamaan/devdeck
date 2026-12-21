#Requires AutoHotkey v2.0

; ============================================================
; P5-03 EXPANSION ENGINE & OFFSET COMPUTATION TESTS
; ============================================================

Test_P5_03_OffsetsAndIndent() {
    ; Leading indent detection & multi-line indent application
    Assert.Equal("    ", SnippetExpander.DetectLeadingIndent("    if (x) {"))
    Assert.Equal("", SnippetExpander.DetectLeadingIndent("no_indent"))
    indented := SnippetExpander.ApplyIndent("line1`nline2`nline3", "  ")
    Assert.Equal("line1`n  line2`n  line3", indented)

    ; Offset computation from end of pasted snippet to first tab stop
    body := "console.log('${1:msg}');`n$0"
    parsed := SnippetParser.ParseBody(body)
    ; text = "console.log('msg');\n" (length 20), stop 1 at offset 13, length 3 ("msg")
    mv := SnippetExpander.ComputeMoveSteps(parsed.text, StrLen(parsed.text), parsed.stops[1].offset, parsed.stops[1].length, 1)
    Assert.Equal("Left", mv.dir)
    Assert.Equal(7, mv.count, "From end (20) back to offset 13 across 1 newline should be 7 Left steps")
    Assert.Equal(3, mv.selectCount, "Should select 3 chars ('msg')")
    Assert.Equal("{Left 7}+{Right 3}", SnippetExpander.BuildSendKeys(mv))

    ; Move from end of stop 1 (16) to $0 (20)
    mv0 := SnippetExpander.ComputeMoveSteps(parsed.text, 16, parsed.stops[2].offset, 0, 1)
    Assert.Equal("Right", mv0.dir)
    Assert.Equal(4, mv0.count)
}

Test("P5-03: SnippetExpander indent & caret offset computation", Test_P5_03_OffsetsAndIndent)
