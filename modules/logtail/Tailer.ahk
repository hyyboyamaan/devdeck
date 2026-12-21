#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK LOGTAIL - FILE TAILER ENGINE (P5-05)
; ============================================================
; Uses CreateFileW (FILE_SHARE_READ|WRITE|DELETE = 7) and
; GetFileInformationByHandle for rotation/truncation detection,
; BOM/UTF-16/UTF-8 decoding, partial-line buffering, and a
; bounded ring buffer.
; ============================================================

class LogTailer {
    path := ""
    maxLines := 50000
    maxLineLen := 4096
    idleFlushMs := 500

    _offset := 0
    _volSerial := 0
    _idxHigh := 0
    _idxLow := 0
    _hasIdentity := false
    _encoding := "" ; "UTF-8" | "UTF-16LE" | "UTF-16BE"
    _pendingBuf := "" ; Buffer of undecoded trailing bytes
    _lines := []
    _lastDataTick := 0
    _flushedPartial := false

    __New(path, opts := "") {
        this.path := path
        if IsObject(opts) {
            if opts.HasOwnProp("maxLines")
                this.maxLines := Max(1, Integer(opts.maxLines))
            if opts.HasOwnProp("maxLineLen")
                this.maxLineLen := Max(64, Integer(opts.maxLineLen))
            if opts.HasOwnProp("idleFlushMs")
                this.idleFlushMs := Max(50, Integer(opts.idleFlushMs))
        }
        this._pendingBuf := Buffer(0)
    }

    Lines() {
        return this._lines
    }

    Clear() {
        this._lines := []
        this._flushedPartial := false
    }

    Poll() {
        if (this.path = "" || !FileExist(this.path))
            return []

        hFile := DllCall("CreateFileW", "wstr", this.path, "uint", 0x80000000, "uint", 7, "ptr", 0, "uint", 3, "uint", 0x80, "ptr", 0, "ptr")
        if (hFile = -1 || hFile = 0)
            return []

        newLines := []
        try {
            info := this._GetFileInfo(hFile)
            if !info.ok
                return []

            ; Rotation check (identity changed)
            if (this._hasIdentity && (info.vol != this._volSerial || info.idxHigh != this._idxHigh || info.idxLow != this._idxLow)) {
                this._ResetFileState(info)
            } else if (!this._hasIdentity) {
                this._ResetFileState(info)
            } else if (info.size < this._offset) {
                ; Truncation check
                this._offset := 0
                this._pendingBuf := Buffer(0)
                this._flushedPartial := false
            }

            if (info.size > this._offset) {
                toRead := info.size - this._offset
                ; Cap single read chunk to 2 MB to avoid huge allocations
                if (toRead > 2097152)
                    toRead := 2097152

                DllCall("SetFilePointerEx", "ptr", hFile, "int64", this._offset, "ptr", 0, "uint", 0, "int")
                chunk := Buffer(toRead, 0)
                bytesRead := 0
                ok := DllCall("ReadFile", "ptr", hFile, "ptr", chunk.Ptr, "uint", toRead, "uint*", &bytesRead, "ptr", 0, "int")
                if (ok && bytesRead > 0) {
                    this._offset += bytesRead
                    this._lastDataTick := A_TickCount
                    newLines := this._ProcessBytes(chunk, bytesRead)
                }
            } else if (this._pendingBuf.Size > 0 && !this._flushedPartial && (A_TickCount - this._lastDataTick >= this.idleFlushMs)) {
                this.FlushPartial()
            }
        } finally {
            DllCall("CloseHandle", "ptr", hFile)
        }
        return newLines
    }

    FlushPartial() {
        if (this._pendingBuf.Size = 0)
            return ""
        txt := this._DecodeBuffer(this._pendingBuf, this._pendingBuf.Size, this._encoding)
        txt := RTrim(txt, "`r")
        if (txt = "")
            return ""
        lineObj := {text: this._TruncateLine(txt), partial: true}
        if (this._flushedPartial && this._lines.Length > 0) {
            this._lines[this._lines.Length] := lineObj
        } else {
            this._PushLine(lineObj)
            this._flushedPartial := true
        }
        return lineObj
    }

    _ResetFileState(info) {
        this._hasIdentity := true
        this._volSerial := info.vol
        this._idxHigh := info.idxHigh
        this._idxLow := info.idxLow
        this._offset := 0
        this._encoding := ""
        this._pendingBuf := Buffer(0)
        this._flushedPartial := false
    }

    _GetFileInfo(hFile) {
        bhfi := Buffer(52, 0)
        if !DllCall("GetFileInformationByHandle", "ptr", hFile, "ptr", bhfi.Ptr, "int")
            return {ok: false}
        vol := NumGet(bhfi, 28, "uint")
        sizeHigh := NumGet(bhfi, 32, "uint")
        sizeLow := NumGet(bhfi, 36, "uint")
        idxHigh := NumGet(bhfi, 44, "uint")
        idxLow := NumGet(bhfi, 48, "uint")
        size := (sizeHigh << 32) | sizeLow
        return {ok: true, vol: vol, idxHigh: idxHigh, idxLow: idxLow, size: size}
    }

    _ProcessBytes(chunk, bytesRead) {
        ; Combine pendingBuf + chunk
        total := this._pendingBuf.Size + bytesRead
        comb := Buffer(total, 0)
        if (this._pendingBuf.Size > 0)
            DllCall("RtlMoveMemory", "ptr", comb.Ptr, "ptr", this._pendingBuf.Ptr, "uptr", this._pendingBuf.Size)
        DllCall("RtlMoveMemory", "ptr", comb.Ptr + this._pendingBuf.Size, "ptr", chunk.Ptr, "uptr", bytesRead)

        startOff := 0
        if (this._encoding = "") {
            det := this._DetectEncoding(comb, total)
            this._encoding := det.encoding
            startOff := det.bomLen
        }

        emitted := []
        ; Scan for LF (0x0A for UTF-8; 0x0A 0x00 for UTF-16LE; 0x00 0x0A for UTF-16BE)
        if (this._encoding = "UTF-16LE" || this._encoding = "UTF-16BE") {
            pos := startOff
            lineStart := startOff
            while (pos + 1 < total) {
                b0 := NumGet(comb, pos, "uchar")
                b1 := NumGet(comb, pos + 1, "uchar")
                isLf := (this._encoding = "UTF-16LE") ? (b0 = 0x0A && b1 = 0x00) : (b0 = 0x00 && b1 = 0x0A)
                if (isLf) {
                    len := pos - lineStart
                    txt := this._DecodeSlice(comb, lineStart, len, this._encoding)
                    emitted.Push(this._CommitCompleteLine(txt))
                    lineStart := pos + 2
                }
                pos += 2
            }
            rem := total - lineStart
            this._pendingBuf := Buffer(rem, 0)
            if (rem > 0)
                DllCall("RtlMoveMemory", "ptr", this._pendingBuf.Ptr, "ptr", comb.Ptr + lineStart, "uptr", rem)
        } else {
            pos := startOff
            lineStart := startOff
            while (pos < total) {
                if (NumGet(comb, pos, "uchar") = 0x0A) {
                    len := pos - lineStart
                    txt := this._DecodeSlice(comb, lineStart, len, "UTF-8")
                    emitted.Push(this._CommitCompleteLine(txt))
                    lineStart := pos + 1
                }
                pos++
            }
            rem := total - lineStart
            this._pendingBuf := Buffer(rem, 0)
            if (rem > 0)
                DllCall("RtlMoveMemory", "ptr", this._pendingBuf.Ptr, "ptr", comb.Ptr + lineStart, "uptr", rem)
        }
        return emitted
    }

    _CommitCompleteLine(txt) {
        txt := RTrim(txt, "`r")
        lineObj := {text: this._TruncateLine(txt), partial: false}
        if (this._flushedPartial && this._lines.Length > 0) {
            this._lines[this._lines.Length] := lineObj
            this._flushedPartial := false
        } else {
            this._PushLine(lineObj)
        }
        return lineObj
    }

    _PushLine(lineObj) {
        if (this._lines.Length >= this.maxLines)
            this._lines.RemoveAt(1)
        this._lines.Push(lineObj)
    }

    _TruncateLine(txt) {
        if (StrLen(txt) > this.maxLineLen)
            return SubStr(txt, 1, this.maxLineLen) " ... [truncated]"
        return txt
    }

    _DetectEncoding(buf, len) {
        if (len >= 3 && NumGet(buf, 0, "uchar") = 0xEF && NumGet(buf, 1, "uchar") = 0xBB && NumGet(buf, 2, "uchar") = 0xBF)
            return {encoding: "UTF-8", bomLen: 3}
        if (len >= 2 && NumGet(buf, 0, "uchar") = 0xFF && NumGet(buf, 1, "uchar") = 0xFE)
            return {encoding: "UTF-16LE", bomLen: 2}
        if (len >= 2 && NumGet(buf, 0, "uchar") = 0xFE && NumGet(buf, 1, "uchar") = 0xFF)
            return {encoding: "UTF-16BE", bomLen: 2}
        ; Heuristic for BOM-less UTF-16LE
        if (len >= 4 && NumGet(buf, 1, "uchar") = 0 && NumGet(buf, 3, "uchar") = 0 && NumGet(buf, 0, "uchar") != 0)
            return {encoding: "UTF-16LE", bomLen: 0}
        return {encoding: "UTF-8", bomLen: 0}
    }

    _DecodeSlice(buf, offset, len, encoding) {
        if (len <= 0)
            return ""
        sub := Buffer(len, 0)
        DllCall("RtlMoveMemory", "ptr", sub.Ptr, "ptr", buf.Ptr + offset, "uptr", len)
        return this._DecodeBuffer(sub, len, encoding)
    }

    _DecodeBuffer(buf, len, encoding) {
        if (len <= 0)
            return ""
        if (encoding = "UTF-16LE")
            return StrGet(buf.Ptr, len // 2, "UTF-16")
        if (encoding = "UTF-16BE") {
            swapped := Buffer(len, 0)
            i := 0
            while (i + 1 < len) {
                NumPut("uchar", NumGet(buf, i + 1, "uchar"), swapped, i)
                NumPut("uchar", NumGet(buf, i, "uchar"), swapped, i + 1)
                i += 2
            }
            return StrGet(swapped.Ptr, len // 2, "UTF-16")
        }
        return StrGet(buf.Ptr, len, "UTF-8")
    }
}
