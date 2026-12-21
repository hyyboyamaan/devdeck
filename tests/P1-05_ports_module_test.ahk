#Requires AutoHotkey v2.0

; ============================================================
; P1-05 Ports Module UI & Actions Tests
; ============================================================
; Tests: BuildItems formatting, FormatDetail preview text,
;        TCP vs UDP action sets, and IsCriticalSystemProcess.
; ============================================================

#Include "..\modules\ports\Ports.ahk"

Test_PortsModule_BuildItemsAndFormat() {
    epTcp := {
        proto: "TCP",
        localAddr: "127.0.0.1",
        port: 3000,
        pid: 4321,
        state: "LISTEN",
        exe: "node.exe",
        cmdline: "node server.js",
        cwd: "C:\code\myapp",
        projectRoot: "C:\code\myapp",
        parentChain: ["pwsh.exe", "WindowsTerminal.exe"],
        accessDenied: false
    }
    epUdp := {
        proto: "UDP",
        localAddr: "0.0.0.0",
        port: 5353,
        pid: 4,
        state: "OPEN",
        exe: "System",
        cmdline: "",
        cwd: "",
        projectRoot: "",
        parentChain: [],
        accessDenied: true
    }

    items := PortsModule.BuildItems([epTcp, epUdp])
    Assert.Equal(2, items.Length, "BuildItems creates 2 items")
    Assert.Equal(":3000  node.exe  ->  C:\code\myapp", items[1].title, "Formats port, exe, and projectRoot")
    Assert.True(InStr(items[1].detail, "node server.js") > 0, "Preview includes cmdline")
    Assert.True(InStr(items[1].detail, "pwsh.exe <- WindowsTerminal.exe") > 0, "Preview includes parent chain")
    Assert.Equal(6, items[1].actions.Length, "TCP item includes Open in Browser action")

    Assert.True(InStr(items[2].subtitle, "[access denied]") > 0, "Protected PID shows access denied")
    Assert.Equal(5, items[2].actions.Length, "UDP item omits Open in Browser action")
}

Test_PortsModule_CriticalSystemCheck() {
    Assert.True(PortsModule.IsCriticalSystemProcess(4, "System"), "PID 4 is critical")
    Assert.True(PortsModule.IsCriticalSystemProcess(600, "lsass.exe"), "lsass.exe is critical")
    Assert.Equal(false, PortsModule.IsCriticalSystemProcess(12345, "node.exe"), "node.exe is not critical")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P1-05 PortsModule BuildItems and FormatDetail", Test_PortsModule_BuildItemsAndFormat)
Test("P1-05 PortsModule IsCriticalSystemProcess", Test_PortsModule_CriticalSystemCheck)
