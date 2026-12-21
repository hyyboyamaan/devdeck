#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PROCINFO MODULE - Native Process Inspection
; ============================================================
;
; Inspects processes via Toolhelp32, QueryFullProcessImageNameW,
; GetProcessTimes, NtQueryInformationProcess, and ReadProcessMemory.
;
; Public interface:
;   ProcInfo.Get(pid)           -> {pid, ppid, exe, exePath, cmdline, cwd, startTime, accessDenied, bitness}
;   ProcInfo.Parents(pid)       -> Array of Get() objects (nearest parent first)
;   ProcInfo.Children(pid)      -> Array of Get() objects
;   ProcInfo.ListAll()          -> Array of {pid, ppid, exe}
;   ProcInfo.Kill(pid, tree?)   -> bool
;
; ============================================================

class ProcInfo {
    static _TH32CS_SNAPPROCESS := 0x00000002
    static _PROCESS_TERMINATE := 0x0001
    static _PROCESS_VM_READ := 0x0010
    static _PROCESS_QUERY_INFORMATION := 0x0400
    static _PROCESS_QUERY_LIMITED_INFORMATION := 0x1000
    static _ERROR_ACCESS_DENIED := 5
    static _MAX_PEB_STRING_BYTES := 32768

    ; --------------------------------------------------------
    ; 1. GET - Inspect a single process (never throws)
    ; --------------------------------------------------------
    static Get(pid) {
        result := {
            pid: 0,
            ppid: 0,
            exe: "",
            exePath: "",
            cmdline: "",
            cwd: "",
            startTime: 0,
            accessDenied: false,
            bitness: 0
        }

        try {
            pid := Integer(pid)
        } catch {
            return result
        }

        if (pid <= 0)
            return result

        result.pid := pid

        ; Snapshot lookup for ppid and exe name.
        snapInfo := this._FindInSnapshot(pid)
        if IsObject(snapInfo) {
            result.ppid := snapInfo.ppid
            result.exe := snapInfo.exe
        }

        ; Limited handle: exePath, startTime, WOW64 bitness.
        hLim := DllCall("OpenProcess",
            "uint", this._PROCESS_QUERY_LIMITED_INFORMATION,
            "int", false,
            "uint", pid,
            "ptr")

        wow64Peb := 0
        if (hLim) {
            try {
                result.exePath := this._QueryImagePath(hLim)
                if (result.exe = "" && result.exePath != "") {
                    SplitPath(result.exePath, &exeName)
                    result.exe := exeName
                }

                result.startTime := this._QueryStartTime(hLim)
                wow64Peb := this._QueryWow64Peb(hLim)
                result.bitness := wow64Peb ? 32 : 64
            } finally {
                DllCall("CloseHandle", "ptr", hLim)
            }
        } else if (A_LastError = this._ERROR_ACCESS_DENIED) {
            result.accessDenied := true
            return result
        }

        ; Full read handle: PEB CommandLine and CurrentDirectory.
        hRead := DllCall("OpenProcess",
            "uint", this._PROCESS_QUERY_INFORMATION | this._PROCESS_VM_READ,
            "int", false,
            "uint", pid,
            "ptr")

        if (!hRead) {
            if (A_LastError = this._ERROR_ACCESS_DENIED)
                result.accessDenied := true
            return result
        }

        try {
            if (result.bitness = 0) {
                wow64Peb := this._QueryWow64Peb(hRead)
                result.bitness := wow64Peb ? 32 : 64
            }

            if (result.bitness = 32) {
                pebData := this._ReadPeb32Strings(hRead, wow64Peb)
            } else {
                pebData := this._ReadPeb64Strings(hRead)
            }

            result.cwd := this._StripTrailingSlash(pebData.cwd)
            result.cmdline := pebData.cmdline
        } finally {
            DllCall("CloseHandle", "ptr", hRead)
        }

        return result
    }

    ; --------------------------------------------------------
    ; 2. PARENTS - Nearest parent first, stop at root or cycle
    ; --------------------------------------------------------
    static Parents(pid) {
        parents := []
        try {
            curPid := Integer(pid)
        } catch {
            return parents
        }

        if (curPid <= 0)
            return parents

        seen := Map(curPid, true)
        curInfo := this.Get(curPid)
        childStart := curInfo.startTime
        nextPid := curInfo.ppid

        while (nextPid > 0 && !seen.Has(nextPid)) {
            seen[nextPid] := true
            pInfo := this.Get(nextPid)

            ; PID reuse guard: parent cannot have started after child.
            if (childStart > 0 && pInfo.startTime > 0 && pInfo.startTime > childStart)
                break

            ; Stop if the parent process no longer exists at all.
            if (pInfo.exe = "" && pInfo.exePath = "" && pInfo.ppid = 0 && !pInfo.accessDenied)
                break

            parents.Push(pInfo)
            childStart := pInfo.startTime
            nextPid := pInfo.ppid
        }

        return parents
    }

    ; --------------------------------------------------------
    ; 3. CHILDREN - Direct children of pid
    ; --------------------------------------------------------
    static Children(pid) {
        children := []
        try {
            targetPid := Integer(pid)
        } catch {
            return children
        }

        if (targetPid <= 0)
            return children

        for entry in this.ListAll() {
            if (entry.ppid = targetPid)
                children.Push(this.Get(entry.pid))
        }

        return children
    }

    ; --------------------------------------------------------
    ; 4. LISTALL - Toolhelp32 process snapshot
    ; --------------------------------------------------------
    static ListAll() {
        list := []
        hSnap := DllCall("CreateToolhelp32Snapshot",
            "uint", this._TH32CS_SNAPPROCESS,
            "uint", 0,
            "ptr")

        if (hSnap = -1 || hSnap = 0)
            return list

        try {
            ; PROCESSENTRY32W x64: size=568, pid=8, ppid=32, szExeFile=44.
            peSize := A_PtrSize = 8 ? 568 : 556
            pidOff := 8
            ppidOff := A_PtrSize = 8 ? 32 : 24
            exeOff := A_PtrSize = 8 ? 44 : 36

            pe := Buffer(peSize, 0)
            NumPut("uint", peSize, pe, 0)

            if !DllCall("Process32FirstW", "ptr", hSnap, "ptr", pe.Ptr, "int")
                return list

            loop {
                list.Push({
                    pid: NumGet(pe, pidOff, "uint"),
                    ppid: NumGet(pe, ppidOff, "uint"),
                    exe: StrGet(pe.Ptr + exeOff, 260, "UTF-16")
                })
            } until !DllCall("Process32NextW", "ptr", hSnap, "ptr", pe.Ptr, "int")
        } finally {
            DllCall("CloseHandle", "ptr", hSnap)
        }

        return list
    }

    ; --------------------------------------------------------
    ; 5. KILL - Terminate process (optionally process tree)
    ; --------------------------------------------------------
    static Kill(pid, tree := false) {
        try {
            targetPid := Integer(pid)
        } catch {
            return false
        }

        if (targetPid <= 0)
            return false

        if (tree) {
            for child in this.Children(targetPid)
                this.Kill(child.pid, true)
        }

        hProc := DllCall("OpenProcess",
            "uint", this._PROCESS_TERMINATE,
            "int", false,
            "uint", targetPid,
            "ptr")

        if (!hProc)
            return false

        try {
            return DllCall("TerminateProcess", "ptr", hProc, "uint", 1, "int") != 0
        } finally {
            DllCall("CloseHandle", "ptr", hProc)
        }
    }

    ; --------------------------------------------------------
    ; INTERNAL HELPERS
    ; --------------------------------------------------------
    static _FindInSnapshot(targetPid) {
        hSnap := DllCall("CreateToolhelp32Snapshot",
            "uint", this._TH32CS_SNAPPROCESS,
            "uint", 0,
            "ptr")

        if (hSnap = -1 || hSnap = 0)
            return ""

        try {
            peSize := A_PtrSize = 8 ? 568 : 556
            pidOff := 8
            ppidOff := A_PtrSize = 8 ? 32 : 24
            exeOff := A_PtrSize = 8 ? 44 : 36

            pe := Buffer(peSize, 0)
            NumPut("uint", peSize, pe, 0)

            if !DllCall("Process32FirstW", "ptr", hSnap, "ptr", pe.Ptr, "int")
                return ""

            loop {
                if (NumGet(pe, pidOff, "uint") = targetPid) {
                    return {
                        pid: targetPid,
                        ppid: NumGet(pe, ppidOff, "uint"),
                        exe: StrGet(pe.Ptr + exeOff, 260, "UTF-16")
                    }
                }
            } until !DllCall("Process32NextW", "ptr", hSnap, "ptr", pe.Ptr, "int")
        } finally {
            DllCall("CloseHandle", "ptr", hSnap)
        }

        return ""
    }

    static _QueryImagePath(hProc) {
        charCount := 32768
        buf := Buffer(charCount * 2, 0)
        ok := DllCall("QueryFullProcessImageNameW",
            "ptr", hProc,
            "uint", 0,
            "ptr", buf.Ptr,
            "uint*", &charCount,
            "int")
        return ok ? StrGet(buf.Ptr, charCount, "UTF-16") : ""
    }

    static _QueryStartTime(hProc) {
        ftCreate := Buffer(8, 0)
        ftExit := Buffer(8, 0)
        ftKernel := Buffer(8, 0)
        ftUser := Buffer(8, 0)
        ok := DllCall("GetProcessTimes",
            "ptr", hProc,
            "ptr", ftCreate.Ptr,
            "ptr", ftExit.Ptr,
            "ptr", ftKernel.Ptr,
            "ptr", ftUser.Ptr,
            "int")
        return ok ? NumGet(ftCreate, 0, "uint64") : 0
    }

    static _QueryWow64Peb(hProc) {
        wow64Peb := 0
        status := DllCall("ntdll\NtQueryInformationProcess",
            "ptr", hProc,
            "int", 26, ; ProcessWow64Information
            "uptr*", &wow64Peb,
            "uint", A_PtrSize,
            "uint*", 0,
            "int")
        return (status = 0) ? wow64Peb : 0
    }

    static _ReadPeb64Strings(hProc) {
        res := {cwd: "", cmdline: ""}
        pbi := Buffer(48, 0)
        status := DllCall("ntdll\NtQueryInformationProcess",
            "ptr", hProc,
            "int", 0, ; ProcessBasicInformation
            "ptr", pbi.Ptr,
            "uint", 48,
            "uint*", 0,
            "int")

        if (status != 0)
            return res

        pebAddr := NumGet(pbi, 8, "uptr")
        if (!pebAddr)
            return res

        procParams := this._ReadPtr(hProc, pebAddr + 0x20, 8)
        if (!procParams)
            return res

        res.cwd := this._ReadUnicodeString64(hProc, procParams + 0x38)
        res.cmdline := this._ReadUnicodeString64(hProc, procParams + 0x70)
        return res
    }

    static _ReadPeb32Strings(hProc, peb32Addr) {
        res := {cwd: "", cmdline: ""}
        if (!peb32Addr)
            return res

        procParams := this._ReadPtr(hProc, peb32Addr + 0x10, 4)
        if (!procParams)
            return res

        res.cwd := this._ReadUnicodeString32(hProc, procParams + 0x24)
        res.cmdline := this._ReadUnicodeString32(hProc, procParams + 0x40)
        return res
    }

    static _ReadPtr(hProc, addr, size) {
        buf := Buffer(size, 0)
        bytesRead := 0
        ok := DllCall("ReadProcessMemory",
            "ptr", hProc,
            "uptr", addr,
            "ptr", buf.Ptr,
            "uptr", size,
            "uptr*", &bytesRead,
            "int")
        if (!ok || bytesRead != size)
            return 0
        return size = 8 ? NumGet(buf, 0, "uint64") : NumGet(buf, 0, "uint")
    }

    static _ReadUnicodeString64(hProc, addr) {
        us := Buffer(16, 0)
        bytesRead := 0
        ok := DllCall("ReadProcessMemory",
            "ptr", hProc,
            "uptr", addr,
            "ptr", us.Ptr,
            "uptr", 16,
            "uptr*", &bytesRead,
            "int")
        if (!ok || bytesRead != 16)
            return ""

        byteLen := NumGet(us, 0, "ushort")
        strPtr := NumGet(us, 8, "uptr")
        return this._ReadRemoteUtf16(hProc, strPtr, byteLen)
    }

    static _ReadUnicodeString32(hProc, addr) {
        us := Buffer(8, 0)
        bytesRead := 0
        ok := DllCall("ReadProcessMemory",
            "ptr", hProc,
            "uptr", addr,
            "ptr", us.Ptr,
            "uptr", 8,
            "uptr*", &bytesRead,
            "int")
        if (!ok || bytesRead != 8)
            return ""

        byteLen := NumGet(us, 0, "ushort")
        strPtr := NumGet(us, 4, "uint")
        return this._ReadRemoteUtf16(hProc, strPtr, byteLen)
    }

    static _ReadRemoteUtf16(hProc, strPtr, byteLen) {
        if (!strPtr || byteLen <= 0)
            return ""

        if (byteLen > this._MAX_PEB_STRING_BYTES)
            byteLen := this._MAX_PEB_STRING_BYTES

        buf := Buffer(byteLen, 0)
        bytesRead := 0
        ok := DllCall("ReadProcessMemory",
            "ptr", hProc,
            "uptr", strPtr,
            "ptr", buf.Ptr,
            "uptr", byteLen,
            "uptr*", &bytesRead,
            "int")
        if (!ok || bytesRead < 2)
            return ""

        return StrGet(buf.Ptr, bytesRead // 2, "UTF-16")
    }

    static _StripTrailingSlash(path) {
        if (StrLen(path) > 3 && SubStr(path, -1) = "\")
            return SubStr(path, 1, -1)
        return path
    }
}
