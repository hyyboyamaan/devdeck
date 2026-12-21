#Requires AutoHotkey v2.0

; ============================================================
; P3-02 ClipForge Detection Layer Tests
; ============================================================

#Include "..\modules\clipforge\Detector.ahk"

Test_P302_StrictKinds() {
    Assert.Equal("json", Detector.TopKind('{"a": 1, "b": [2, 3]}'), "Detects JSON")
    Assert.Equal("jsonl", Detector.TopKind('{"a":1}`n{"a":2}'), "Detects JSONL")
    Assert.Equal("jwt", Detector.TopKind("eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0In0.sig"), "Detects JWT above base64")
    Assert.Equal("unix-timestamp", Detector.TopKind("1700000000"), "Detects 10-digit unix timestamp")
    Assert.Equal("iso-date", Detector.TopKind("2026-12-21T19:00:00Z"), "Detects ISO date")
    Assert.Equal("url", Detector.TopKind("https://example.com/path?a=1"), "Detects URL")
    Assert.Equal("uuid-list", Detector.TopKind("550e8400-e29b-41d4-a716-446655440000`n550e8400-e29b-41d4-a716-446655440001"), "Detects UUID list")
    Assert.Equal("email-list", Detector.TopKind("a@b.com`nc@d.org"), "Detects email list")
}

Test_P302_HeuristicAndNegatives() {
    Assert.Equal("base64", Detector.TopKind("SGVsbG8gd29ybGQh"), "Detects base64 printable text")
    Assert.Equal("csv", Detector.TopKind("name,age`nAlice,30`nBob,25"), "Detects CSV")
    Assert.Equal("tsv", Detector.TopKind("name`tage`nAlice`t30"), "Detects TSV")
    Assert.Equal("markdown-table", Detector.TopKind("| a | b |`n| --- | --- |`n| 1 | 2 |"), "Detects markdown table")
    Assert.Equal("sql", Detector.TopKind("SELECT id, name FROM users WHERE active = 1;"), "Detects SQL")
    Assert.Equal("xml", Detector.TopKind("<root><item>1</item></root>"), "Detects XML")
    Assert.Equal("html", Detector.TopKind("<div><span>hi</span></div>"), "Detects HTML")
    Assert.Equal("stack-trace", Detector.TopKind("Traceback (most recent call last):`n  File `"a.py`", line 1"), "Detects Python stack trace")
    Assert.Equal("plain-lines", Detector.TopKind("hello world"), "Plain text falls back to plain-lines")
    Assert.Equal("plain-lines", Detector.TopKind("12345"), "Short number is not unix-timestamp")
}

Test("P3-02 Detector strict kinds", Test_P302_StrictKinds)
Test("P3-02 Detector heuristics & negatives", Test_P302_HeuristicAndNegatives)
