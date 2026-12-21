#Requires AutoHotkey v2.0

; ============================================================
; P5-02 SNIPPET SOURCES & LANGUAGE SCOPE TESTS
; ============================================================

Test_P5_02_SourcesAndScope() {
    baseDir := A_Temp "\devdeck_p5_02_" A_TickCount
    vscUser := baseDir "\vscode_user"
    wsDir := baseDir "\proj\.vscode"
    DirCreate(vscUser)
    DirCreate(wsDir)

    FileAppend('{"Py Print": {"prefix": "pr", "body": "print($1)", "description": "Python print"}}', vscUser "\python.json", "UTF-8")
    FileAppend('{"JS Log": {"prefix": "clg", "body": "console.log($1)"}}', vscUser "\javascript.json", "UTF-8")
    FileAppend('{"Global Header": {"prefix": "hdr", "body": "// Header"}}', vscUser "\global.code-snippets", "UTF-8")
    FileAppend('{"Scoped Py": {"prefix": "bpy", "scope": "python,cython", "body": "def $1(): pass"}}', wsDir "\team.code-snippets", "UTF-8")

    all := SnippetSources.LoadFromDirs([
        {path: vscUser, source: "vscode-user"},
        {path: wsDir, source: "workspace"}
    ])
    Assert.Equal(4, all.Length, "Should load all 4 snippets across user and workspace dirs")

    pyOnly := SnippetSources.FilterByLanguage(all, "python")
    Assert.Equal(3, pyOnly.Length, "Python context should include python.json, global, and python-scoped workspace snippet, excluding javascript.json")

    jsOnly := SnippetSources.FilterByLanguage(all, "javascript")
    Assert.Equal(2, jsOnly.Length, "JavaScript context should include javascript.json and global")

    idx := SnippetSources.IndexByPrefix(pyOnly)
    Assert.True(idx.Has("pr") && idx.Has("bpy") && idx.Has("hdr"), "Prefix index should contain matching python/global prefixes")
    Assert.True(!idx.Has("clg"), "Prefix index for python should not contain JS-only prefix")

    try DirDelete(baseDir, true)
}

Test("P5-02: Snippet sources loader & language scope filtering", Test_P5_02_SourcesAndScope)
