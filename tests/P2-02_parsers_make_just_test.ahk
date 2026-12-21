#Requires AutoHotkey v2.0

; ============================================================
; P2-02 Makefile and justfile Parser Tests
; ============================================================

#Include "..\modules\commanddeck\parsers\Makefile.ahk"
#Include "..\modules\commanddeck\parsers\Justfile.ahk"

Test_P202_MakefileParser() {
    mk := '
    (
    CC := gcc
    include common.mk
    .PHONY: all build test

    %.o: %.c
    	$(CC) -c $<

    ## Build the project
    build:
    	echo building

    test: build ## Run unit tests
    	echo testing
    )'

    cmds := MakefileParser.ParseContent(mk, "C:\repo")
    Assert.Equal(2, cmds.Length, "Ignores .PHONY, %, variables, and includes")
    Assert.Equal("build", cmds[1].name, "First target is build")
    Assert.Equal("make build", cmds[1].command, "Make command formatted")
    Assert.Equal("Build the project", cmds[1].description, "Preceding ## doc comment captured")
    Assert.Equal("test", cmds[2].name, "Second target is test")
    Assert.Equal("Run unit tests", cmds[2].description, "Inline ## doc comment captured")
}

Test_P202_JustfileParser() {
    jf := '
    (
    set shell := ["pwsh", "-c"]
    port := "3000"

    # Start dev server
    dev env="local":
        echo {{env}}

    @lint:
        echo lint
    )'

    cmds := JustfileParser.ParseContent(jf, "C:\repo")
    Assert.Equal(2, cmds.Length, "Parses 2 just recipes, ignoring set/variables")
    Assert.Equal("dev", cmds[1].name, "First recipe is dev")
    Assert.Equal("just dev", cmds[1].command, "Just command formatted")
    Assert.True(InStr(cmds[1].description, "Start dev server") > 0, "Doc comment captured")
    Assert.True(InStr(cmds[1].description, 'env="local"') > 0, "Parameters shown in description")
    Assert.Equal("lint", cmds[2].name, "Quiet @lint recipe name stripped of @")
}

Test("P2-02 Makefile parser", Test_P202_MakefileParser)
Test("P2-02 justfile parser", Test_P202_JustfileParser)
