#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK RESILIENCE - ONERROR & RE-ENTRANCY GUARDS (P7-03)
; ============================================================

class Resilience {
    static _locks := Map()
    static _installed := false
    static _errorCount := 0

    static InstallOnError(swallow := true) {
        if this._installed
            return
        this._installed := true
        OnError((err, mode) => this._HandleError(err, mode, swallow))
    }

    static _HandleError(err, mode, swallow) {
        this._errorCount++
        detail := (IsObject(err) ? err.Message : String(err))
        loc := IsObject(err) ? (" @ " err.File ":" err.Line " (" err.What ")") : ""
        stk := IsObject(err) && err.HasOwnProp("Stack") ? ("`n" err.Stack) : ""
        Log.Error("Unhandled error [" mode "]: " detail loc stk)
        return swallow ? 1 : 0
    }

    static ErrorCount() {
        return this._errorCount
    }

    static TryEnter(key) {
        if this._locks.Has(key) && this._locks[key]
            return false
        this._locks[key] := true
        return true
    }

    static Leave(key) {
        this._locks[key] := false
    }

    static IsActive(key) {
        return this._locks.Has(key) && this._locks[key]
    }
}
