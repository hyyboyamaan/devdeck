#Requires AutoHotkey v2.0

; ============================================================
; P2-05 CommandDeck Runner Tests
; ============================================================

#Include "..\modules\commanddeck\Runner.ahk"

Test_P205_QuotingAcrossShells() {
    cmd := 'echo "hi $USER" && echo %PATH%'

    qPwsh := CommandRunner.QuotePwsh("it's a test")
    Assert.Equal("'it''s a test'", qPwsh, "PowerShell single-quote escaping")

    qBash := CommandRunner.QuoteBash("it's a test")
    Assert.Equal("'it'\''s a test'", qBash, "Bash single-quote escaping")

    wtPwsh := CommandRunner.BuildSpawnCommand(cmd, "C:\My Projects\app", "pwsh", true)
    Assert.True(InStr(wtPwsh, 'wt.exe -w 0 new-tab -d "C:\My Projects\app" pwsh.exe -NoExit -Command ') = 1, "WT pwsh spawn preserves spaces in path")

    fallbackCmd := CommandRunner.BuildSpawnCommand("npm run dev", "C:\repo", "cmd", false)
    Assert.Equal('cmd.exe /k "npm run dev"', fallbackCmd, "Fallback cmd /k without WT")

    bashCmd := CommandRunner.BuildSpawnCommand("echo $HOME && ls", "C:\repo", "bash", false)
    Assert.True(InStr(bashCmd, "bash.exe -c 'echo $HOME && ls; exec bash'") = 1, "Bash spawn wraps with exec bash")
}

Test_P205_CanInjectGuard() {
    ctxMatch := {kind: "terminal", cwd: "C:\repo\app\"}
    ctxMismatch := {kind: "terminal", cwd: "C:\other"}
    ctxEditor := {kind: "editor", cwd: "C:\repo\app"}

    Assert.True(CommandRunner.CanInject(ctxMatch, "C:\repo\app"), "Allows inject when terminal cwd matches")
    Assert.Equal(false, CommandRunner.CanInject(ctxMismatch, "C:\repo\app"), "Blocks inject on cwd mismatch")
    Assert.Equal(false, CommandRunner.CanInject(ctxEditor, "C:\repo\app"), "Blocks inject on non-terminal")
    Assert.True(CommandRunner.CanInject(ctxMismatch, "C:\repo\app", true), "Allows inject when forced")
}

Test("P2-05 Runner quoting across shells", Test_P205_QuotingAcrossShells)
Test("P2-05 Runner CanInject guard", Test_P205_CanInjectGuard)
