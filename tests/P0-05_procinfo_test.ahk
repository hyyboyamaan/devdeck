#Requires AutoHotkey v2.0

; ============================================================
; P0-05 ProcInfo Module Tests
; ============================================================
; Tests: Get (self, 64-bit child, 32-bit WOW64 child, protected, invalid),
;        Parents, Children, ListAll, Kill.
;
; harness.ahk and core\Exec.ahk are included by run.ahk.
; ============================================================

#Include "..\core\ProcInfo.ahk"

Test_ProcInfo_Self() {
    myPid := ProcessExist()
    info := ProcInfo.Get(myPid)

    Assert.Equal(myPid, info.pid, "Get returns own PID")
    Assert.True(info.ppid > 0, "Get returns non-zero parent PID")
    Assert.True(InStr(info.exe, "AutoHotkey") > 0, "Get returns exe name")
    Assert.True(InStr(info.exePath, "AutoHotkey64.exe") > 0, "Get returns full exePath")
    Assert.True(InStr(info.cmdline, "run.ahk") > 0, "Get reads own cmdline from PEB")
    Assert.True(info.cwd != "", "Get reads own cwd from PEB")
    Assert.True(info.startTime > 0, "Get returns process startTime")
    Assert.Equal(64, info.bitness, "Own process is 64-bit")
    Assert.Equal(false, info.accessDenied, "Own process is not accessDenied")
}

Test_ProcInfo_Live64BitChild() {
    targetDir := RTrim(A_Temp, "\")
    pid := Exec.Spawn(
        'C:\Windows\System32\cmd.exe /c ping -n 10 127.0.0.1',
        {cwd: targetDir}
    )
    Assert.True(pid > 0, "Spawned 64-bit cmd.exe")

    try {
        Sleep(150)
        info := ProcInfo.Get(pid)

        Assert.Equal(pid, info.pid, "64-bit child pid matches")
        Assert.Equal(ProcessExist(), info.ppid, "64-bit child ppid is current process")
        Assert.Equal(64, info.bitness, "64-bit cmd.exe detected as 64-bit")
        Assert.Equal(StrLower(targetDir), StrLower(info.cwd), "64-bit PEB cwd matches")
        Assert.True(InStr(info.cmdline, "ping") > 0, "64-bit PEB cmdline matches")
        Assert.Equal(false, info.accessDenied, "64-bit child is readable")
    } finally {
        ProcInfo.Kill(pid, true)
    }
}

Test_ProcInfo_Live32BitChild() {
    wow64Cmd := "C:\Windows\SysWOW64\cmd.exe"
    if !FileExist(wow64Cmd)
        return ; 32-bit subsystem not present

    targetDir := RTrim(A_Temp, "\")
    pid := Exec.Spawn(
        wow64Cmd ' /c ping -n 10 127.0.0.1',
        {cwd: targetDir}
    )
    Assert.True(pid > 0, "Spawned 32-bit SysWOW64 cmd.exe")

    try {
        Sleep(150)
        info := ProcInfo.Get(pid)

        Assert.Equal(pid, info.pid, "32-bit child pid matches")
        Assert.Equal(32, info.bitness, "SysWOW64 cmd.exe detected as 32-bit")
        Assert.Equal(StrLower(targetDir), StrLower(info.cwd), "32-bit PEB32 cwd matches")
        Assert.True(InStr(info.cmdline, "ping") > 0, "32-bit PEB32 cmdline matches")
        Assert.Equal(false, info.accessDenied, "32-bit child is readable")
    } finally {
        ProcInfo.Kill(pid, true)
    }
}

Test_ProcInfo_Parents() {
    myPid := ProcessExist()
    self := ProcInfo.Get(myPid)
    parents := ProcInfo.Parents(myPid)

    Assert.True(parents.Length >= 1, "Parents returns at least one ancestor")
    Assert.Equal(self.ppid, parents[1].pid, "First parent is immediate ppid")

    seen := Map(myPid, true)
    for p in parents {
        Assert.True(!seen.Has(p.pid), "Parents stops on cycles (no duplicate PIDs)")
        seen[p.pid] := true
    }
}

Test_ProcInfo_ChildrenAndKill() {
    pid := Exec.Spawn("C:\Windows\System32\cmd.exe /c ping -n 10 127.0.0.1")
    Assert.True(pid > 0, "Spawned child for Children/Kill test")

    found := false
    try {
        Sleep(150)
        for c in ProcInfo.Children(ProcessExist()) {
            if (c.pid = pid) {
                found := true
                break
            }
        }
        Assert.True(found, "Children includes spawned child")
        Assert.True(ProcInfo.Kill(pid, true), "Kill terminates spawned child tree")
        Sleep(100)
        Assert.Equal(0, ProcessExist(pid), "Killed process no longer exists")
    } finally {
        if ProcessExist(pid)
            ProcInfo.Kill(pid, true)
    }
}

Test_ProcInfo_ListAll() {
    list := ProcInfo.ListAll()
    Assert.True(list.Length > 5, "ListAll returns running processes")

    myPid := ProcessExist()
    found := false
    for entry in list {
        if (entry.pid = myPid) {
            found := true
            break
        }
    }
    Assert.True(found, "ListAll includes current process")
}

Test_ProcInfo_InvalidAndProtected() {
    bad0 := ProcInfo.Get(0)
    Assert.Equal(0, bad0.pid, "Get(0) returns empty record without throwing")

    badNeg := ProcInfo.Get(-5)
    Assert.Equal(0, badNeg.pid, "Get(-5) returns empty record without throwing")

    badMissing := ProcInfo.Get(99999999)
    Assert.Equal("", badMissing.exe, "Get(nonexistent) returns empty exe")

    Assert.Equal(false, ProcInfo.Kill(99999999), "Kill(nonexistent) returns false")

    ; PID 4 is Windows System process (protected)
    sysInfo := ProcInfo.Get(4)
    Assert.Equal(4, sysInfo.pid, "Get(4) does not throw on System process")
    Assert.True(sysInfo.accessDenied || sysInfo.cwd = "", "Get(4) degrades gracefully")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-05 ProcInfo self", Test_ProcInfo_Self)
Test("P0-05 ProcInfo 64-bit child PEB", Test_ProcInfo_Live64BitChild)
Test("P0-05 ProcInfo 32-bit WOW64 child PEB", Test_ProcInfo_Live32BitChild)
Test("P0-05 ProcInfo parents chain", Test_ProcInfo_Parents)
Test("P0-05 ProcInfo children and kill", Test_ProcInfo_ChildrenAndKill)
Test("P0-05 ProcInfo list all", Test_ProcInfo_ListAll)
Test("P0-05 ProcInfo invalid and protected", Test_ProcInfo_InvalidAndProtected)
