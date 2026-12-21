#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PORTS COLLECTOR (iphlpapi GetExtendedTcp/UdpTable)
; ============================================================
;
; Collects listening TCP and UDP endpoints (IPv4 + IPv6) with
; owner PID, process metadata, parent chain, and project root
; attribution. Caches per-PID metadata keyed by startTime.
;
; Dependencies:
;   ProcInfo.ahk, ContextDetect.ahk, Log.ahk
;
; Public interface:
;   PortsCollector.Collect() -> Array of endpoint objects
;
; ============================================================

class PortsCollector {
    static _AF_INET := 2
    static _AF_INET6 := 23
    static _TCP_TABLE_OWNER_PID_LISTENER := 3
    static _UDP_TABLE_OWNER_PID := 1
    static _ERROR_INSUFFICIENT_BUFFER := 122

    static _procCache := Map()

    static ClearCache() {
        this._procCache := Map()
    }

    ; --------------------------------------------------------
    ; 1. COLLECT - Live listening TCP + UDP endpoints
    ; --------------------------------------------------------
    static Collect() {
        endpoints := []
        for row in this._QueryTcp4()
            endpoints.Push(row)
        for row in this._QueryTcp6()
            endpoints.Push(row)
        for row in this._QueryUdp4()
            endpoints.Push(row)
        for row in this._QueryUdp6()
            endpoints.Push(row)

        out := []
        for ep in endpoints {
            meta := this._GetAttributedMeta(ep.pid)
            out.Push({
                proto: ep.proto,
                localAddr: ep.localAddr,
                port: ep.port,
                pid: ep.pid,
                state: ep.state,
                exe: meta.exe,
                cmdline: meta.cmdline,
                cwd: meta.cwd,
                projectRoot: meta.projectRoot,
                parentChain: meta.parentChain,
                accessDenied: meta.accessDenied
            })
        }
        return out
    }

    ; --------------------------------------------------------
    ; 2. TABLE QUERIES (iphlpapi)
    ; --------------------------------------------------------
    static _QueryTcp4() {
        buf := this._CallExtendedTcpTable(this._AF_INET)
        return buf ? this.ParseTcp4Table(buf) : []
    }

    static _QueryTcp6() {
        buf := this._CallExtendedTcpTable(this._AF_INET6)
        return buf ? this.ParseTcp6Table(buf) : []
    }

    static _QueryUdp4() {
        buf := this._CallExtendedUdpTable(this._AF_INET)
        return buf ? this.ParseUdp4Table(buf) : []
    }

    static _QueryUdp6() {
        buf := this._CallExtendedUdpTable(this._AF_INET6)
        return buf ? this.ParseUdp6Table(buf) : []
    }

    static _CallExtendedTcpTable(af) {
        size := 0
        DllCall("iphlpapi\GetExtendedTcpTable", "ptr", 0, "uint*", &size, "int", true, "uint", af, "int", this._TCP_TABLE_OWNER_PID_LISTENER, "uint", 0, "uint")
        if (size <= 0)
            return 0
        buf := Buffer(size, 0)
        rc := DllCall("iphlpapi\GetExtendedTcpTable", "ptr", buf.Ptr, "uint*", &size, "int", true, "uint", af, "int", this._TCP_TABLE_OWNER_PID_LISTENER, "uint", 0, "uint")
        return (rc = 0) ? buf : 0
    }

    static _CallExtendedUdpTable(af) {
        size := 0
        DllCall("iphlpapi\GetExtendedUdpTable", "ptr", 0, "uint*", &size, "int", true, "uint", af, "int", this._UDP_TABLE_OWNER_PID, "uint", 0, "uint")
        if (size <= 0)
            return 0
        buf := Buffer(size, 0)
        rc := DllCall("iphlpapi\GetExtendedUdpTable", "ptr", buf.Ptr, "uint*", &size, "int", true, "uint", af, "int", this._UDP_TABLE_OWNER_PID, "uint", 0, "uint")
        return (rc = 0) ? buf : 0
    }

    ; --------------------------------------------------------
    ; 3. PURE TABLE PARSERS (unit-tested against buffers)
    ; --------------------------------------------------------
    static ParseTcp4Table(buf) {
        rows := []
        if (!buf || buf.Size < 4)
            return rows
        count := NumGet(buf, 0, "uint")
        off := 4
        loop count {
            if (off + 24 > buf.Size)
                break
            state := NumGet(buf, off, "uint")
            addr := this._FormatIPv4(NumGet(buf, off + 4, "uint"))
            port := this._Ntohs(NumGet(buf, off + 8, "ushort"))
            pid := NumGet(buf, off + 20, "uint")
            rows.Push({proto: "TCP", localAddr: addr, port: port, pid: pid, state: state = 2 ? "LISTEN" : String(state)})
            off += 24
        }
        return rows
    }

    static ParseTcp6Table(buf) {
        rows := []
        if (!buf || buf.Size < 4)
            return rows
        count := NumGet(buf, 0, "uint")
        off := 4
        loop count {
            if (off + 56 > buf.Size)
                break
            addr := this._FormatIPv6(buf, off)
            port := this._Ntohs(NumGet(buf, off + 20, "ushort"))
            state := NumGet(buf, off + 48, "uint")
            pid := NumGet(buf, off + 52, "uint")
            rows.Push({proto: "TCP6", localAddr: addr, port: port, pid: pid, state: state = 2 ? "LISTEN" : String(state)})
            off += 56
        }
        return rows
    }

    static ParseUdp4Table(buf) {
        rows := []
        if (!buf || buf.Size < 4)
            return rows
        count := NumGet(buf, 0, "uint")
        off := 4
        loop count {
            if (off + 12 > buf.Size)
                break
            addr := this._FormatIPv4(NumGet(buf, off, "uint"))
            port := this._Ntohs(NumGet(buf, off + 4, "ushort"))
            pid := NumGet(buf, off + 8, "uint")
            rows.Push({proto: "UDP", localAddr: addr, port: port, pid: pid, state: "OPEN"})
            off += 12
        }
        return rows
    }

    static ParseUdp6Table(buf) {
        rows := []
        if (!buf || buf.Size < 4)
            return rows
        count := NumGet(buf, 0, "uint")
        off := 4
        loop count {
            if (off + 28 > buf.Size)
                break
            addr := this._FormatIPv6(buf, off)
            port := this._Ntohs(NumGet(buf, off + 20, "ushort"))
            pid := NumGet(buf, off + 24, "uint")
            rows.Push({proto: "UDP6", localAddr: addr, port: port, pid: pid, state: "OPEN"})
            off += 28
        }
        return rows
    }

    static _Ntohs(netShort) {
        return ((netShort & 0xFF) << 8) | ((netShort >> 8) & 0xFF)
    }

    static _FormatIPv4(ipUint) {
        b1 := ipUint & 0xFF
        b2 := (ipUint >> 8) & 0xFF
        b3 := (ipUint >> 16) & 0xFF
        b4 := (ipUint >> 24) & 0xFF
        return b1 "." b2 "." b3 "." b4
    }

    static _FormatIPv6(buf, offset) {
        allZero := true
        loop 16 {
            if (NumGet(buf, offset + A_Index - 1, "uchar") != 0) {
                allZero := false
                break
            }
        }
        if (allZero)
            return "::"
        ; Check ::1
        isLoopback := true
        loop 15 {
            if (NumGet(buf, offset + A_Index - 1, "uchar") != 0) {
                isLoopback := false
                break
            }
        }
        if (isLoopback && NumGet(buf, offset + 15, "uchar") = 1)
            return "::1"

        out := ""
        loop 8 {
            hi := NumGet(buf, offset + (A_Index - 1) * 2, "uchar")
            lo := NumGet(buf, offset + (A_Index - 1) * 2 + 1, "uchar")
            out .= (A_Index > 1 ? ":" : "") Format("{:x}", (hi << 8) | lo)
        }
        return out
    }

    ; --------------------------------------------------------
    ; 4. PROCESS ATTRIBUTION & CACHING
    ; --------------------------------------------------------
    static _GetAttributedMeta(pid) {
        if (pid <= 0) {
            return {exe: "", cmdline: "", cwd: "", projectRoot: "", parentChain: [], accessDenied: false}
        }

        proc := ProcInfo.Get(pid)
        if (this._procCache.Has(pid)) {
            cached := this._procCache[pid]
            if (cached.startTime = proc.startTime && proc.startTime > 0)
                return cached.meta
        }

        parents := ProcInfo.Parents(pid)
        meta := this.AttributeProcess(proc, parents, (d) => ContextDetect.FindProjectRoot(d))

        if (proc.startTime > 0) {
            this._procCache[pid] := {startTime: proc.startTime, meta: meta}
        }
        return meta
    }

    static AttributeProcess(proc, parents, findRootFn) {
        projectRoot := ""
        cwd := proc.HasOwnProp("cwd") ? proc.cwd : ""

        if (cwd != "")
            projectRoot := findRootFn.Call(cwd)

        if (projectRoot = "" && (parents is Array)) {
            for p in parents {
                pCwd := (IsObject(p) && p.HasOwnProp("cwd")) ? p.cwd : ""
                if (pCwd != "") {
                    r := findRootFn.Call(pCwd)
                    if (r != "") {
                        projectRoot := r
                        if (cwd = "")
                            cwd := pCwd
                        break
                    }
                }
            }
        }

        if (projectRoot = "" && proc.HasOwnProp("cmdline") && proc.cmdline != "") {
            pos := 1
            while RegExMatch(proc.cmdline, '([A-Za-z]:\\[^"\s<>|?*]+)', &m, pos) {
                cand := m[1]
                pos := m.Pos + m.Len
                if FileExist(cand) {
                    SplitPath(cand, , &dir)
                    cand := dir
                }
                if (cand != "") {
                    r := findRootFn.Call(cand)
                    if (r != "") {
                        projectRoot := r
                        break
                    }
                }
            }
        }

        parentNames := []
        if (parents is Array) {
            for p in parents {
                if (IsObject(p) && p.HasOwnProp("exe") && p.exe != "")
                    parentNames.Push(p.exe)
            }
        }

        return {
            exe: proc.HasOwnProp("exe") ? proc.exe : "",
            cmdline: proc.HasOwnProp("cmdline") ? proc.cmdline : "",
            cwd: cwd,
            projectRoot: projectRoot,
            parentChain: parentNames,
            accessDenied: proc.HasOwnProp("accessDenied") ? proc.accessDenied : false
        }
    }
}
