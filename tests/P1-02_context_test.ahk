#Requires AutoHotkey v2.0

; ============================================================
; P1-02 ContextDetect (Terminals) Tests
; ============================================================
; Tests: ParseTitlePath, FindProjectRoot walk-up & markers,
;        IsShellExe, PickTerminalCandidate (single, most-recent
;        hook wins, unhooked ambiguity), and live Capture(0).
; ============================================================

#Include "..\core\Win.ahk"
#Include "..\core\Uia.ahk"
#Include "..\core\ContextDetect.ahk"

Test_ContextDetect_ParseTitlePath() {
    Assert.Equal(
        "C:\Users\dev\repo",
        ContextDetect.ParseTitlePath("Administrator: C:\Users\dev\repo - pwsh"),
        "Extracts drive path from terminal title"
    )
    Assert.Equal(
        "C:\",
        ContextDetect.ParseTitlePath("C:\"),
        "Preserves drive root backslash"
    )
    Assert.Equal(
        "",
        ContextDetect.ParseTitlePath("C:\Windows\System32\cmd.exe"),
        "Ignores executable paths in title"
    )
    Assert.Equal(
        "",
        ContextDetect.ParseTitlePath("Windows PowerShell"),
        "Returns empty when title has no path"
    )
}

Test_ContextDetect_FindProjectRoot() {
    base := A_Temp "\DevDeckProjTest_" ProcessExist()
    sub := base "\src\nested\deep"
    DirCreate(sub)
    FileAppend("{}", base "\package.json", "UTF-8")

    try {
        Assert.Equal(base, ContextDetect.FindProjectRoot(sub), "Walks up to find package.json")
        Assert.Equal(base, ContextDetect.FindProjectRoot(base), "Finds marker in startDir itself")
        Assert.Equal("", ContextDetect.FindProjectRoot(A_Temp "\NonExistent_DevDeck_Dir_12345"), "Returns empty when no marker found")
    } finally {
        try DirDelete(base, true)
    }
}

Test_ContextDetect_PickTerminalCandidate() {
    c1 := {pid: 101, exe: "pwsh.exe", cwd: "C:\a", cwdSource: "shell-hook", hookTimestampMs: 1000}
    c2 := {pid: 102, exe: "pwsh.exe", cwd: "C:\b", cwdSource: "shell-hook", hookTimestampMs: 2000}
    cNoHook1 := {pid: 201, exe: "cmd.exe", cwd: "C:\x", cwdSource: "peb", hookTimestampMs: 0}
    cNoHook2 := {pid: 202, exe: "cmd.exe", cwd: "C:\y", cwdSource: "peb", hookTimestampMs: 0}

    pSingle := ContextDetect.PickTerminalCandidate([c1])
    Assert.Equal(false, pSingle.ambiguous, "Single candidate is not ambiguous")
    Assert.Equal(101, pSingle.candidate.pid, "Single candidate selected")

    pRecent := ContextDetect.PickTerminalCandidate([c1, c2])
    Assert.Equal(false, pRecent.ambiguous, "Most recent hook resolves multi-tab")
    Assert.Equal(102, pRecent.candidate.pid, "Most recent hook candidate selected")

    pAmb := ContextDetect.PickTerminalCandidate([cNoHook1, cNoHook2])
    Assert.True(pAmb.ambiguous, "Multiple unhooked candidates report ambiguity")
    Assert.Equal(2, pAmb.candidates.Length, "Ambiguous result preserves candidate list")
}

Test_ContextDetect_CaptureDoesNotThrow() {
    ctx := ContextDetect.Capture(999999999)
    Assert.Equal("none", ctx.cwdSource, "Invalid hwnd returns safe Context")
    Assert.Equal("", ctx.cwd, "Invalid hwnd returns empty cwd")
    Assert.Equal("other", ctx.kind, "Invalid hwnd returns kind other")

    ; Prove invalid non-zero hwnd returns "none" even when foreground window has a path-like title
    g := Gui(, "C:\Users\dev\repo - pwsh")
    try {
        g.Show("w200 h80")
        ctxInvalid := ContextDetect.Capture(999999999)
        Assert.Equal("none", ctxInvalid.cwdSource, "Invalid hwnd gives none even with path-titled foreground window")
    } finally {
        try g.Destroy()
    }

    Assert.True(ContextDetect.IsShellExe("pwsh.exe"), "pwsh.exe recognized as shell")
    Assert.Equal(false, ContextDetect.IsShellExe("notepad.exe"), "notepad.exe not a shell")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P1-02 ContextDetect ParseTitlePath", Test_ContextDetect_ParseTitlePath)
Test("P1-02 ContextDetect FindProjectRoot", Test_ContextDetect_FindProjectRoot)
Test("P1-02 ContextDetect PickTerminalCandidate", Test_ContextDetect_PickTerminalCandidate)
Test("P1-02 ContextDetect Capture safe & IsShellExe", Test_ContextDetect_CaptureDoesNotThrow)
