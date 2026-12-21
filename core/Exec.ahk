
#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK EXEC MODULE - Process Runner
; ============================================================
;
; Process execution with output capture, timeout, and cleanup.
;
; Dependencies:
;   None required by this module.
;
; Public interface:
;   Exec.Capture(cmdLine, opts?)
;   Exec.Spawn(cmdLine, opts?)
;
; Capture options:
;   cwd, timeoutMs, env, stdin, hidden, encoding
;
; Spawn options:
;   cwd, env, hidden
;
; ============================================================

class Exec {
    static DEFAULT_TIMEOUT := 10000
    static _tempCounter := 0

    ; Windows constants
    static _CREATE_NO_WINDOW := 0x08000000
    static _CREATE_UNICODE_ENVIRONMENT := 0x00000400
    static _STARTF_USESTDHANDLES := 0x00000100
    static _WAIT_OBJECT_0 := 0
    static _WAIT_TIMEOUT := 0x00000102
    static _INFINITE := 0xFFFFFFFF
    static _INVALID_HANDLE_VALUE := -1

    ; --------------------------------------------------------
    ; 1. CAPTURE - Run command and capture output
    ; --------------------------------------------------------
    static Capture(cmdLine, opts := "") {
        timeoutMs := this._GetOpt(opts, "timeoutMs", this.DEFAULT_TIMEOUT)
        cwd := this._GetOpt(opts, "cwd", "")
        hidden := this._GetOpt(opts, "hidden", true)
        encoding := this._GetOpt(opts, "encoding", "UTF-8")
        stdin := this._GetOpt(opts, "stdin", "")

        ; Build optional environment block.
        envBuf := 0
        envOpt := this._GetOpt(opts, "env", "")
        if (envOpt is Map)
            envBuf := this._BuildEnvBlock(envOpt)

        ; Initialize handles and paths for guaranteed cleanup.
        stdoutHandle := 0
        stderrHandle := 0
        stdinHandle := 0
        processHandle := 0
        threadHandle := 0

        stdoutPath := ""
        stderrPath := ""
        stdinPath := ""

        timedOut := false
        exitCode := 0

        try {
            ; Create inheritable temporary files.
            ; File redirection avoids pipe-buffer deadlocks when
            ; the child writes output before consuming stdin.
            stdoutHandle := this._CreateTempFile(&stdoutPath)
            stderrHandle := this._CreateTempFile(&stderrPath)
            stdinHandle := this._CreateTempFile(&stdinPath)

            ; Write stdin to its temporary file.
            if (stdin != "")
                this._WriteTextToHandle(stdinHandle, stdin, encoding)

            ; Rewind stdin file so the child reads from its beginning.
            if !DllCall("SetFilePointerEx",
                "ptr", stdinHandle,
                "int64", 0,
                "ptr", 0,
                "uint", 0,
                "int") {
                throw Error("Could not rewind stdin temporary file.", -1)
            }

            ; Build writable command-line buffer.
            cmdBuf := Buffer(StrPut(cmdLine, "UTF-16") * 2, 0)
            StrPut(cmdLine, cmdBuf, "UTF-16")

            ; Build optional current-directory buffer.
            cwdBuf := 0
            if (cwd != "") {
                cwdBuf := Buffer(StrPut(cwd, "UTF-16") * 2, 0)
                StrPut(cwd, cwdBuf, "UTF-16")
            }

            ; Build optional Unicode environment buffer.
            envPtr := 0
            creationFlags := hidden ? this._CREATE_NO_WINDOW : 0

            if (envBuf) {
                envPtr := envBuf.Ptr
                creationFlags |= this._CREATE_UNICODE_ENVIRONMENT
            }

            ; Correct STARTUPINFO layout for the current architecture.
            si := this._CreateStartupInfo(true)

            ; Assign child standard handles.
            ptrSize := A_PtrSize

            if (ptrSize = 8) {
                stdinOffset := 80
                stdoutOffset := 88
                stderrOffset := 96
            } else {
                stdinOffset := 56
                stdoutOffset := 60
                stderrOffset := 64
            }

            NumPut("ptr", stdinHandle, si, stdinOffset)
            NumPut("ptr", stdoutHandle, si, stdoutOffset)
            NumPut("ptr", stderrHandle, si, stderrOffset)

            ; PROCESS_INFORMATION:
            ; x64 = 24 bytes; x86 = 16 bytes.
            pi := Buffer((ptrSize * 2) + 8, 0)

            success := DllCall("CreateProcessW",
                "ptr", 0,
                "ptr", cmdBuf.Ptr,
                "ptr", 0,
                "ptr", 0,
                "int", true,
                "uint", creationFlags,
                "ptr", envPtr,
                "ptr", cwdBuf ? cwdBuf.Ptr : 0,
                "ptr", si.Ptr,
                "ptr", pi.Ptr,
                "int")

            if !success {
                errorCode := A_LastError
                throw Error(
                    "CreateProcessW failed. Windows error: " errorCode,
                    -1
                )
            }

            ; Read process information.
            processHandle := NumGet(pi, 0, "ptr")
            threadHandle := NumGet(pi, ptrSize, "ptr")

            ; The primary thread handle is no longer needed.
            if (threadHandle) {
                DllCall("CloseHandle", "ptr", threadHandle)
                threadHandle := 0
            }

            ; Wait for process completion or timeout.
            if (timeoutMs < 0)
                timeoutMs := 0

            waitResult := DllCall("WaitForSingleObject",
                "ptr", processHandle,
                "uint", timeoutMs,
                "uint")

            if (waitResult = this._WAIT_TIMEOUT) {
                timedOut := true

                ; Terminate and wait for the process to finish.
                DllCall("TerminateProcess",
                    "ptr", processHandle,
                    "uint", 1)

                DllCall("WaitForSingleObject",
                    "ptr", processHandle,
                    "uint", this._INFINITE)
            } else if (waitResult != this._WAIT_OBJECT_0) {
                errorCode := A_LastError
                throw Error(
                    "WaitForSingleObject failed. Windows error: " errorCode,
                    -1
                )
            }

            ; Retrieve process exit code.
            exitBuffer := Buffer(4, 0)

            if !DllCall("GetExitCodeProcess",
                "ptr", processHandle,
                "ptr", exitBuffer.Ptr,
                "int") {
                errorCode := A_LastError
                throw Error(
                    "GetExitCodeProcess failed. Windows error: " errorCode,
                    -1
                )
            }

            exitCode := NumGet(exitBuffer, 0, "uint")

        } finally {
            ; Close every handle, including handles created before
            ; a failure occurred.
            if (threadHandle)
                DllCall("CloseHandle", "ptr", threadHandle)

            if (processHandle)
                DllCall("CloseHandle", "ptr", processHandle)

            if (stdoutHandle)
                DllCall("CloseHandle", "ptr", stdoutHandle)

            if (stderrHandle)
                DllCall("CloseHandle", "ptr", stderrHandle)

            if (stdinHandle)
                DllCall("CloseHandle", "ptr", stdinHandle)
        }

        ; Read captured output only after the child has exited and
        ; the parent's file handles have been closed.
        try {
            Stdout := stdoutPath != "" ? FileRead(stdoutPath, encoding) : ""
            Stderr := stderrPath != "" ? FileRead(stderrPath, encoding) : ""

        } finally {
            ; Remove temporary files.
            this._DeleteTempFile(stdoutPath)
            this._DeleteTempFile(stderrPath)
            this._DeleteTempFile(stdinPath)
        }

        return {
            exitCode: exitCode,
            stdout: Stdout,
            stderr: Stderr,
            timedOut: timedOut
        }
    }

    ; --------------------------------------------------------
    ; 2. SPAWN - Run command detached, return PID
    ; --------------------------------------------------------
    static Spawn(cmdLine, opts := "") {
        cwd := this._GetOpt(opts, "cwd", "")
        hidden := this._GetOpt(opts, "hidden", true)

        ; Build writable command-line buffer.
        cmdBuf := Buffer(StrPut(cmdLine, "UTF-16") * 2, 0)
        StrPut(cmdLine, cmdBuf, "UTF-16")

        ; Build optional current-directory buffer.
        cwdBuf := 0
        if (cwd != "") {
            cwdBuf := Buffer(StrPut(cwd, "UTF-16") * 2, 0)
            StrPut(cwd, cwdBuf, "UTF-16")
        }

        ; Build optional environment block.
        envBuf := 0
        envOpt := this._GetOpt(opts, "env", "")
        if (envOpt is Map)
            envBuf := this._BuildEnvBlock(envOpt)

        envPtr := 0
        creationFlags := hidden ? this._CREATE_NO_WINDOW : 0

        if (envBuf) {
            envPtr := envBuf.Ptr
            creationFlags |= this._CREATE_UNICODE_ENVIRONMENT
        }

        ; STARTUPINFO with architecture-correct size.
        si := this._CreateStartupInfo(false)

        ptrSize := A_PtrSize
        pi := Buffer((ptrSize * 2) + 8, 0)

        success := DllCall("CreateProcessW",
            "ptr", 0,
            "ptr", cmdBuf.Ptr,
            "ptr", 0,
            "ptr", 0,
            "int", false,
            "uint", creationFlags,
            "ptr", envPtr,
            "ptr", cwdBuf ? cwdBuf.Ptr : 0,
            "ptr", si.Ptr,
            "ptr", pi.Ptr,
            "int")

        if !success {
            errorCode := A_LastError
            throw Error(
                "Spawn failed. CreateProcessW error: " errorCode,
                -1
            )
        }

        processHandle := NumGet(pi, 0, "ptr")
        threadHandle := NumGet(pi, ptrSize, "ptr")
        pid := NumGet(pi, ptrSize * 2, "uint")

        ; Spawn does not need to retain either handle.
        if (threadHandle)
            DllCall("CloseHandle", "ptr", threadHandle)

        if (processHandle)
            DllCall("CloseHandle", "ptr", processHandle)

        return pid
    }

    ; --------------------------------------------------------
    ; 3. HELPER: Create architecture-correct STARTUPINFO
    ; --------------------------------------------------------
    static _CreateStartupInfo(useStdHandles := false) {
        if (A_PtrSize = 8) {
            size := 104
            flagsOffset := 60
        } else {
            size := 68
            flagsOffset := 44
        }

        si := Buffer(size, 0)
        NumPut("uint", size, si, 0)

        if (useStdHandles)
            NumPut("uint", this._STARTF_USESTDHANDLES, si, flagsOffset)

        return si
    }

    ; --------------------------------------------------------
    ; 4. HELPER: Create an inheritable temporary file
    ; --------------------------------------------------------
    static _CreateTempFile(&path) {
        ; SECURITY_ATTRIBUTES layout:
        ; x64: 24 bytes, pointer at offset 8, inherit flag at 16.
        ; x86: 12 bytes, pointer at offset 4, inherit flag at 8.
        ptrSize := A_PtrSize
        saSize := ptrSize = 8 ? 24 : 12
        securityDescriptorOffset := ptrSize = 8 ? 8 : 4
        inheritOffset := ptrSize = 8 ? 16 : 8

        sa := Buffer(saSize, 0)
        NumPut("uint", saSize, sa, 0)
        NumPut("ptr", 0, sa, securityDescriptorOffset)
        NumPut("uint", 1, sa, inheritOffset)

        loop 20 {
            this._tempCounter += 1

            path := A_Temp "\DevDeckExec_" ProcessExist() "_" A_TickCount "_" this._tempCounter ".tmp"

            pathBuf := Buffer(StrPut(path, "UTF-16") * 2, 0)
            StrPut(path, pathBuf, "UTF-16")

            handle := DllCall("CreateFileW",
                "ptr", pathBuf.Ptr,
                "uint", 0xC0000000, ; GENERIC_READ | GENERIC_WRITE
                "uint", 0x00000007, ; FILE_SHARE_READ | WRITE | DELETE
                "ptr", sa.Ptr,
                "uint", 1,          ; CREATE_NEW
                "uint", 0x00000100, ; FILE_ATTRIBUTE_TEMPORARY
                "ptr", 0,
                "ptr")

            if (handle != this._INVALID_HANDLE_VALUE)
                return handle
        }

        throw Error("Could not create a unique temporary file.", -1)
    }

    ; --------------------------------------------------------
    ; 5. HELPER: Write encoded text to a Windows file handle
    ; --------------------------------------------------------
    static _WriteTextToHandle(handle, value, encoding := "UTF-8") {
        ; UTF-8 can require up to four bytes per character.
        ; This allocation also accommodates UTF-16 and common
        ; Windows code pages.
        data := Buffer((StrLen(value) + 1) * 4, 0)

        charOrByteCount := StrPut(value, data, encoding)

        ; StrPut includes the NUL terminator in its return count;
        ; exclude it so WriteFile does not append a NUL byte to stdin.
        byteCount := InStr(encoding, "UTF-16")
            ? (charOrByteCount - 1) * 2
            : (charOrByteCount - 1)

        if (byteCount <= 0)
            return

        written := Buffer(4, 0)

        if !DllCall("WriteFile",
            "ptr", handle,
            "ptr", data.Ptr,
            "uint", byteCount,
            "ptr", written.Ptr,
            "ptr", 0,
            "int") {
            errorCode := A_LastError
            throw Error(
                "Writing stdin failed. Windows error: " errorCode,
                -1
            )
        }

        if (NumGet(written, 0, "uint") != byteCount)
            throw Error("Incomplete write to stdin temporary file.", -1)
    }

    ; --------------------------------------------------------
    ; 6. HELPER: Delete temporary file
    ; --------------------------------------------------------
    static _DeleteTempFile(path) {
        if (path = "")
            return

        try {
            if FileExist(path)
                FileDelete(path)
        }
    }

    ; --------------------------------------------------------
    ; 7. HELPER: Build environment block Buffer from Map
    ; --------------------------------------------------------
    static _BuildEnvBlock(envMap) {
        entries := []
        totalBytes := 2 ; trailing UTF-16 NUL terminator

        for key, value in envMap {
            key := String(key)
            value := String(value)

            if InStr(key, "=")
                throw Error("Environment variable names cannot contain '='.")

            entry := key "=" value
            entries.Push(entry)
            totalBytes += (StrLen(entry) + 1) * 2
        }

        buf := Buffer(totalBytes, 0)
        offset := 0
        for entry in entries {
            StrPut(entry, buf.Ptr + offset, "UTF-16")
            offset += (StrLen(entry) + 1) * 2
        }

        return buf
    }

    ; --------------------------------------------------------
    ; 8. HELPER: Read option from Map or Object
    ; --------------------------------------------------------
    static _GetOpt(opts, key, defaultVal) {
        if !IsSet(opts) || !IsObject(opts)
            return defaultVal
        if (opts is Map)
            return opts.Has(key) ? opts[key] : defaultVal
        return opts.HasOwnProp(key) ? opts.%key% : defaultVal
    }
}
