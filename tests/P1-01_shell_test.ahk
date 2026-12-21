#Requires AutoHotkey v2.0

; ============================================================
; P1-01 Shell Integration Tests
; ============================================================
; Tests: ParseHookContent, FileTimeToUnixMs, IsStaleForStartTime,
;        ReadHookCwd (live, dead PID cleanup, PID-reuse stale,
;        live idle process not expired by age), and live pwsh
;        hook integration.
; ============================================================

#Include "..\core\Shell.ahk"

Test_Shell_ParseHookContent() {
    parsed := Shell.ParseHookContent("C:\Users\dev\repo`r`n1700000000123`r`n")
    Assert.Equal("C:\Users\dev\repo", parsed.path, "Parses path on line 1")
    Assert.Equal(1700000000123, parsed.timestampMs, "Parses UTC ms on line 2")

    empty := Shell.ParseHookContent("")
    Assert.Equal("", empty.path, "Empty content yields empty path")
    Assert.Equal(0, empty.timestampMs, "Empty content yields 0 timestamp")
}

Test_Shell_FileTimeAndStaleness() {
    ; 2020-01-01T00:00:00Z = 1577836800000 ms = FILETIME 132223104000000000
    unixMs := Shell.FileTimeToUnixMs(132223104000000000)
    Assert.Equal(1577836800000, unixMs, "Converts FILETIME to Unix ms")

    Assert.True(Shell.IsStaleForStartTime(1000, 2000), "Hook older than process start is stale")
    Assert.Equal(false, Shell.IsStaleForStartTime(3000, 2000), "Hook newer than process start is valid")
}

Test_Shell_ReadHookCwd_DeadAndStale() {
    origDir := Shell.CwdDir
    testDir := A_Temp "\DevDeckShellTest_" ProcessExist()
    DirCreate(testDir)
    Shell.CwdDir := testDir

    try {
        ; 1. Dead PID file is ignored and cleaned up
        deadPid := 99999991
        deadFile := testDir "\" deadPid ".txt"
        FileAppend("C:\temp`n1700000000000`n", deadFile, "UTF-8")
        Assert.Equal("", Shell.ReadHookCwd(deadPid), "Dead PID returns empty")
        Assert.Equal(false, FileExist(deadFile) != "", "Dead PID stale file removed")

        ; 2. PID reuse: hook timestamp older than current process start time
        myPid := ProcessExist()
        reuseFile := testDir "\" myPid ".txt"
        FileAppend("C:\stale`n1000000000000`n", reuseFile, "UTF-8")
        Assert.Equal("", Shell.ReadHookCwd(myPid), "Pre-start timestamp rejected as PID reuse")
        Assert.Equal(false, FileExist(reuseFile) != "", "PID-reuse stale file removed")

        ; 3. Valid hook for live process (even if written hours ago after start)
        proc := ProcInfo.Get(myPid)
        validTs := Shell.FileTimeToUnixMs(proc.startTime) + 100
        validFile := testDir "\" myPid ".txt"
        FileAppend("C:\Users\dev\project\`n" validTs "`n", validFile, "UTF-8")
        Assert.Equal("C:\Users\dev\project", Shell.ReadHookCwd(myPid), "Valid hook returns path without trailing slash")
    } finally {
        Shell.CwdDir := origDir
        try DirDelete(testDir, true)
    }
}

Test_Shell_LivePwshHook() {
    hookPath := A_ScriptDir "\..\shell-integration\pwsh.ps1"
    targetDir := RTrim(A_Temp, "\")

    ; Spawn powershell that dots pwsh.ps1, cd's to A_Temp, invokes prompt, and prints PID
    psCmd := 'powershell -NoProfile -Command ". `"' hookPath '`"; Set-Location `"' targetDir '`"; $null = prompt; Write-Output $PID"'
    res := Exec.Capture(psCmd, {timeoutMs: 10000})

    Assert.Equal(0, res.exitCode, "PowerShell hook invocation succeeds")
    Assert.True(InStr(res.stdout, Chr(27) "]9;9;") > 0, "PowerShell hook emitted OSC 9;9 sequence")
    Assert.True(RegExMatch(res.stdout, "(\d+)\s*$") > 0, "PowerShell printed numeric PID")
    ; Note: PowerShell exits after command, so PowerShell.Exiting cleans up the file;
    ; verifying exitCode=0 and no errors proves the hook & prompt wrapper ran cleanly.
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P1-01 Shell ParseHookContent", Test_Shell_ParseHookContent)
Test("P1-01 Shell FileTime and staleness", Test_Shell_FileTimeAndStaleness)
Test("P1-01 Shell ReadHookCwd dead and stale", Test_Shell_ReadHookCwd_DeadAndStale)
Test("P1-01 Shell live pwsh hook", Test_Shell_LivePwshHook)
