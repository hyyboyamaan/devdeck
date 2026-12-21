#Requires AutoHotkey v2.0

; ============================================================
; P5-04 SNIPPETFORGE OVERLAY & AUTHORING TESTS
; ============================================================

Test_P5_04_AuthoringAndCollisions() {
    baseDir := A_Temp "\devdeck_p5_04_" A_TickCount
    DirCreate(baseDir)
    uFile := baseDir "\user.code-snippets"
    vscDir := baseDir "\vscode"
    DirCreate(vscDir)

    ; Authoring save -> parse -> expand
    ok := SnippetAuthoring.SaveSnippet(uFile, "My Arrow", "arr", "const ${1:fn} = ($2) => {$0};", "javascript", "Arrow fn")
    Assert.True(ok)
    loaded := SnippetParser.ParseFile(uFile)
    Assert.Equal(1, loaded.Length)
    Assert.Equal("arr", loaded[1].prefix)
    parsed := SnippetParser.ParseBody(loaded[1].body)
    Assert.Equal("const fn = () => {};", parsed.text)

    ; Save another snippet with colliding prefix & check collision detection
    SnippetAuthoring.SaveSnippet(uFile, "Alt Arrow", "arr", "($1) => $0", "javascript")
    loaded2 := SnippetParser.ParseFile(uFile)
    cols := SnippetAuthoring.FindPrefixCollisions(loaded2)
    Assert.True(cols.Has("arr"), "Colliding prefix 'arr' should be detected")
    Assert.Equal(2, cols["arr"].Length)

    ; BuildItems tags collision
    mod := SnippetForgeModule()
    items := mod.BuildItems(loaded2, Context())
    Assert.True(items.Length = 4, "Should include 2 action items + 2 snippet items")
    Assert.Equal("COLLISION", items[3].tag)

    ; Delete snippet
    Assert.True(SnippetAuthoring.DeleteSnippet(uFile, "Alt Arrow"))
    loaded3 := SnippetParser.ParseFile(uFile)
    Assert.Equal(1, loaded3.Length)

    ; Import from VS Code dir
    FileAppend('{"Imported": {"prefix": "imp", "body": "import $1 from `'$2`';"}}', vscDir "\js.code-snippets", "UTF-8")
    cnt := SnippetAuthoring.ImportFromVsCode(vscDir, uFile)
    Assert.Equal(1, cnt)

    try DirDelete(baseDir, true)
}

Test("P5-04: SnippetForge authoring, collisions, delete & VS Code import", Test_P5_04_AuthoringAndCollisions)
