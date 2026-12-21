#Requires AutoHotkey v2.0

; ============================================================
; P1-04 Ports Collector Tests
; ============================================================
; Tests: ParseTcp4Table, ParseUdp4Table, ParseTcp6Table,
;        AttributeProcess (direct cwd, parent fallback, cmdline
;        path fallback, accessDenied), and live Collect().
; ============================================================

#Include "..\modules\ports\Collector.ahk"

Test_PortsCollector_ParseTcp4AndUdp4() {
    ; Synthetic MIB_TCPTABLE_OWNER_PID with 1 row: 127.0.0.1:8123 LISTEN PID 4242
    buf := Buffer(4 + 24, 0)
    NumPut("uint", 1, buf, 0)
    NumPut("uint", 2, buf, 4)          ; MIB_TCP_STATE_LISTEN
    NumPut("uint", 0x0100007F, buf, 8) ; 127.0.0.1
    NumPut("ushort", ((8123 & 0xFF) << 8) | ((8123 >> 8) & 0xFF), buf, 12)
    NumPut("uint", 4242, buf, 24)

    rows := PortsCollector.ParseTcp4Table(buf)
    Assert.Equal(1, rows.Length, "Parsed 1 TCP4 row")
    Assert.Equal("TCP", rows[1].proto, "TCP4 proto")
    Assert.Equal("127.0.0.1", rows[1].localAddr, "TCP4 addr")
    Assert.Equal(8123, rows[1].port, "TCP4 port")
    Assert.Equal(4242, rows[1].pid, "TCP4 pid")
    Assert.Equal("LISTEN", rows[1].state, "TCP4 state")

    ; Synthetic MIB_UDPTABLE_OWNER_PID with 1 row: 0.0.0.0:5353 PID 1111
    ubuf := Buffer(4 + 12, 0)
    NumPut("uint", 1, ubuf, 0)
    NumPut("uint", 0, ubuf, 4)
    NumPut("ushort", ((5353 & 0xFF) << 8) | ((5353 >> 8) & 0xFF), ubuf, 8)
    NumPut("uint", 1111, ubuf, 12)

    urows := PortsCollector.ParseUdp4Table(ubuf)
    Assert.Equal(1, urows.Length, "Parsed 1 UDP4 row")
    Assert.Equal("UDP", urows[1].proto, "UDP4 proto")
    Assert.Equal(5353, urows[1].port, "UDP4 port")
    Assert.Equal(1111, urows[1].pid, "UDP4 pid")
}

Test_PortsCollector_AttributeProcess() {
    fakeFindRoot := (d) => InStr(d, "C:\repo") ? "C:\repo" : ""

    ; 1. Direct cwd attribution
    m1 := PortsCollector.AttributeProcess(
        {exe: "python.exe", cmdline: "python -m http.server 8123", cwd: "C:\repo\sub", accessDenied: false},
        [],
        fakeFindRoot
    )
    Assert.Equal("C:\repo", m1.projectRoot, "Direct cwd resolves projectRoot")

    ; 2. Parent fallback when child has empty cwd / accessDenied
    m2 := PortsCollector.AttributeProcess(
        {exe: "node.exe", cmdline: "", cwd: "", accessDenied: true},
        [{exe: "pwsh.exe", cwd: "C:\repo\app"}],
        fakeFindRoot
    )
    Assert.Equal("C:\repo", m2.projectRoot, "Parent fallback resolves projectRoot")
    Assert.True(m2.accessDenied, "Preserves accessDenied flag")

    ; 3. Cmdline path fallback
    m3 := PortsCollector.AttributeProcess(
        {exe: "node.exe", cmdline: "node C:\repo\server.js", cwd: "C:\Windows", accessDenied: false},
        [],
        fakeFindRoot
    )
    Assert.Equal("C:\repo", m3.projectRoot, "Cmdline path fallback resolves projectRoot")
}

Test_PortsCollector_LiveCollect() {
    PortsCollector.ClearCache()
    rows := PortsCollector.Collect()
    Assert.True(rows is Array, "Collect returns an Array without throwing")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P1-04 PortsCollector parse TCP4/UDP4 buffers", Test_PortsCollector_ParseTcp4AndUdp4)
Test("P1-04 PortsCollector AttributeProcess", Test_PortsCollector_AttributeProcess)
Test("P1-04 PortsCollector live Collect", Test_PortsCollector_LiveCollect)
