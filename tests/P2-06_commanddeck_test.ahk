#Requires AutoHotkey v2.0

; ============================================================
; P2-06 CommandDeck Module Tests
; ============================================================

#Include "..\modules\commanddeck\CommandDeck.ahk"

Test_P206_CollectWithDevDeckJson() {
    base := A_Temp "\DevDeckCmdDeck_" ProcessExist()
    DirCreate(base)
    FileAppend('{"scripts":{"dev":"vite","build":"tsc"}}', base "\package.json", "UTF-8")
    FileAppend('{"commands":[{"name":"custom-lint","command":"eslint ."}]}', base "\.devdeck.json", "UTF-8")

    try {
        cmds := CommandDeckModule.CollectCommands(base)
        Assert.Equal(3, cmds.Length, "Aggregates package.json + .devdeck.json commands")
        Assert.Equal("custom-lint", cmds[3].name, "Includes custom command from .devdeck.json")
    } finally {
        try DirDelete(base, true)
    }
}

Test_P206_FrecencyAndPinRanking() {
    c1 := Command({source: "package.json", name: "build", command: "npm run build"})
    c2 := Command({source: "package.json", name: "dev", command: "npm run dev"})
    c3 := Command({source: "Makefile", name: "test", command: "make test"})

    hist := Map("entries", Map(), "recent_projects", [])
    CommandDeckModule.RecordUse(hist, "C:\repo", c2)
    CommandDeckModule.RecordUse(hist, "C:\repo", c2)
    CommandDeckModule.TogglePin(hist, "C:\repo", c3)

    ranked := CommandDeckModule.RankCommands([c1, c2, c3], hist, "C:\repo")
    Assert.Equal("test", ranked[1].name, "Pinned command ranks first")
    Assert.Equal("dev", ranked[2].name, "Higher-frecency command ranks second")
    Assert.Equal("build", ranked[3].name, "Unused command ranks third")
}

Test("P2-06 CommandDeck CollectCommands + .devdeck.json", Test_P206_CollectWithDevDeckJson)
Test("P2-06 CommandDeck frecency & pin ranking", Test_P206_FrecencyAndPinRanking)
