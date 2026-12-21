#Requires AutoHotkey v2.0

; ============================================================
; P1-03 ContextDetect (Editors & Explorer) Tests
; ============================================================
; Tests: ParseVsCodeTitle, ParseJetBrainsTitle, LanguageFromPath.
; ============================================================

Test_ContextDetect_VsCodeTitle() {
    p1 := ContextDetect.ParseVsCodeTitle("● ContextDetect.ahk - devdeck - Visual Studio Code")
    Assert.Equal("ContextDetect.ahk", p1.filePath, "VS Code dirty file parsed")
    Assert.Equal("devdeck", p1.workspace, "VS Code workspace parsed")

    p2 := ContextDetect.ParseVsCodeTitle("C:\repo\src\app.ts - my-app (Workspace) - Visual Studio Code - Insiders")
    Assert.Equal("C:\repo\src\app.ts", p2.filePath, "VS Code Insiders full file path parsed")
    Assert.Equal("my-app", p2.workspace, "VS Code (Workspace) suffix stripped")

    p3 := ContextDetect.ParseVsCodeTitle("devdeck - Cursor")
    Assert.Equal("", p3.filePath, "Workspace-only title has empty filePath")
    Assert.Equal("devdeck", p3.workspace, "Cursor workspace parsed")
}

Test_ContextDetect_JetBrainsTitle() {
    j1 := ContextDetect.ParseJetBrainsTitle("devdeck [C:\Users\dev\devdeck] – main.py")
    Assert.Equal("devdeck", j1.workspace, "JetBrains workspace parsed")
    Assert.Equal("C:\Users\dev\devdeck", j1.workspacePath, "JetBrains bracketed path parsed")
    Assert.Equal("main.py", j1.filePath, "JetBrains file parsed")

    j2 := ContextDetect.ParseJetBrainsTitle("my-proj - Server.java")
    Assert.Equal("my-proj", j2.workspace, "JetBrains ASCII-dash workspace parsed")
    Assert.Equal("Server.java", j2.filePath, "JetBrains ASCII-dash file parsed")
}

Test_ContextDetect_LanguageFromPath() {
    Assert.Equal("ahk", ContextDetect.LanguageFromPath("ContextDetect.ahk"), "ahk extension mapped")
    Assert.Equal("typescript", ContextDetect.LanguageFromPath("C:\src\index.ts"), "ts extension mapped")
    Assert.Equal("python", ContextDetect.LanguageFromPath("script.py"), "py extension mapped")
    Assert.Equal("powershell", ContextDetect.LanguageFromPath("pwsh.ps1"), "ps1 extension mapped")
    Assert.Equal("json", ContextDetect.LanguageFromPath("package.json"), "json extension mapped")
    Assert.Equal("", ContextDetect.LanguageFromPath("README"), "no extension returns empty")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P1-03 ContextDetect VS Code title", Test_ContextDetect_VsCodeTitle)
Test("P1-03 ContextDetect JetBrains title", Test_ContextDetect_JetBrainsTitle)
Test("P1-03 ContextDetect LanguageFromPath", Test_ContextDetect_LanguageFromPath)
