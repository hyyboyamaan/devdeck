#Requires AutoHotkey v2.0

; ============================================================
; P5-01 SNIPPET FORMAT PARSER TESTS
; ============================================================

Test_P5_01_JsonAndBodyGrammar() {
    jsonc := '
    (
    {
        // A comment
        "Console Log": {
            "prefix": ["clg", "log"],
            "scope": "javascript,typescript",
            "body": [
                "console.log('${1:label}:', $1);",
                "$0"
            ],
            "description": "Log to console",
        }
    }
    )'
    snips := SnippetParser.ParseJson(jsonc, "js")
    Assert.Equal(1, snips.Length, "Should parse 1 snippet from JSONC")
    Assert.Equal("clg", snips[1].prefix)
    Assert.Equal(2, snips[1].prefixes.Length)

    ; Parse body with mirrored tab stop & $0
    parsed := SnippetParser.ParseBody(snips[1].body)
    Assert.Equal("console.log('label:', label);`n", parsed.text)
    Assert.Equal(2, parsed.stops.Length, "Should have stops $1 and $0")
    Assert.Equal(1, parsed.stops[1].index)
    Assert.Equal("label", parsed.stops[1].default)
    Assert.Equal(1, parsed.stops[1].mirrors.Length, "Second $1 should be recorded as mirror")
    Assert.Equal(0, parsed.stops[2].index, "$0 should be last")

    ; Choices, nested placeholders, and variables with defaults
    vars := Map("TM_FILENAME", "app.ts", "TM_FILENAME_BASE", "app", "WORKSPACE_NAME", "devdeck")
    body2 := "// ${TM_FILENAME} (${WORKSPACE_NAME:none}) - ${1|info,warn,error|}: ${2:outer ${3:inner}}"
    p2 := SnippetParser.ParseBody(body2, vars)
    Assert.Equal("// app.ts (devdeck) - info: outer inner", p2.text)
    Assert.Equal(3, p2.stops.Length)
    Assert.Equal(3, p2.stops[1].choices.Length)
    Assert.Equal("warn", p2.stops[1].choices[2])
    Assert.Equal("outer inner", p2.stops[2].default)
    Assert.Equal("inner", p2.stops[3].default)

    ; Malformed input safety
    bad := SnippetParser.ParseJson("{not valid json")
    Assert.Equal(0, bad.Length)
    pBad := SnippetParser.ParseBody("unclosed ${1:foo")
    Assert.True(StrLen(pBad.text) > 0, "Malformed brace should not crash")
}

Test("P5-01: VS Code snippet JSONC & body grammar parser", Test_P5_01_JsonAndBodyGrammar)
