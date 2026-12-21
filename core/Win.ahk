#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK WIN HELPERS MODULE
; ============================================================
;
; Monitor enumeration (with work areas & per-monitor DPI),
; border-compensated window placement (MoveTo), WaitFor,
; GetTopLevelFromPoint, and window metadata helpers.
;
; Dependencies:
;   WinGeom.ahk, Log.ahk
;
; ============================================================

#Include "WinGeom.ahk"

class Win {
    static _SWP_NOZORDER := 0x0004
    static _SWP_NOACTIVATE := 0x0010

    ; --------------------------------------------------------
    ; 1. MONITORS - Enumerate monitors with work area & DPI
    ; --------------------------------------------------------
    static Monitors() {
        monitors := []
        cb := CallbackCreate(
            (hMon, hdc, lprc, lParam) => (
                monitors.Push(this._ReadMonitorInfo(hMon, monitors.Length + 1)),
                true
            ),
            "Fast",
            4
        )
        try {
            DllCall("EnumDisplayMonitors", "ptr", 0, "ptr", 0, "ptr", cb, "ptr", 0, "int")
        } finally {
            CallbackFree(cb)
        }
        return monitors
    }

    static MonitorForWindow(hwnd) {
        hMon := DllCall("MonitorFromWindow", "ptr", hwnd ? hwnd : 0, "uint", 2, "ptr")
        if (!hMon)
            return ""
        for idx, m in this.Monitors() {
            if (m.hMonitor = hMon)
                return m
        }
        return this._ReadMonitorInfo(hMon, 1)
    }

    static _ReadMonitorInfo(hMon, idx) {
        mi := Buffer(40, 0)
        NumPut("uint", 40, mi, 0)
        monRect := {left: 0, top: 0, right: A_ScreenWidth, bottom: A_ScreenHeight}
        workRect := {left: 0, top: 0, right: A_ScreenWidth, bottom: A_ScreenHeight}
        isPrimary := false

        if DllCall("GetMonitorInfoW", "ptr", hMon, "ptr", mi.Ptr, "int") {
            monRect := {
                left: NumGet(mi, 4, "int"),
                top: NumGet(mi, 8, "int"),
                right: NumGet(mi, 12, "int"),
                bottom: NumGet(mi, 16, "int")
            }
            workRect := {
                left: NumGet(mi, 20, "int"),
                top: NumGet(mi, 24, "int"),
                right: NumGet(mi, 28, "int"),
                bottom: NumGet(mi, 32, "int")
            }
            isPrimary := (NumGet(mi, 36, "uint") & 1) != 0
        }

        dpiX := 96
        dpiY := 96
        try {
            DllCall("shcore\GetDpiForMonitor", "ptr", hMon, "int", 0, "uint*", &dpiX, "uint*", &dpiY, "int")
        }
        if (dpiX <= 0)
            dpiX := 96

        return {
            hMonitor: hMon,
            index: idx,
            isPrimary: isPrimary,
            dpi: dpiX,
            scale: dpiX / 96.0,
            monitor: monRect,
            work: workRect
        }
    }

    ; --------------------------------------------------------
    ; 2. MOVETO - Border-compensated placement
    ; --------------------------------------------------------
    static GetFrameMargins(hwnd) {
        zero := {left: 0, top: 0, right: 0, bottom: 0}
        if (!hwnd || !DllCall("IsWindow", "ptr", hwnd, "int"))
            return zero

        winRect := Buffer(16, 0)
        extRect := Buffer(16, 0)

        if !DllCall("GetWindowRect", "ptr", hwnd, "ptr", winRect.Ptr, "int")
            return zero

        hr := DllCall("dwmapi\DwmGetWindowAttribute",
            "ptr", hwnd,
            "uint", 9, ; DWMWA_EXTENDED_FRAME_BOUNDS
            "ptr", extRect.Ptr,
            "uint", 16,
            "int")

        if (hr != 0)
            return zero

        return {
            left: NumGet(extRect, 0, "int") - NumGet(winRect, 0, "int"),
            top: NumGet(extRect, 4, "int") - NumGet(winRect, 4, "int"),
            right: NumGet(winRect, 8, "int") - NumGet(extRect, 8, "int"),
            bottom: NumGet(winRect, 12, "int") - NumGet(extRect, 12, "int")
        }
    }

    static MoveTo(hwnd, rect, opts := "") {
        if (!hwnd || !DllCall("IsWindow", "ptr", hwnd, "int"))
            return false

        try {
            minMax := WinGetMinMax("ahk_id " hwnd)
            if (minMax != 0)
                WinRestore("ahk_id " hwnd)
        } catch as e {
            Log.Warn("Win.MoveTo restore failed", e.Message)
        }

        margins := this.GetFrameMargins(hwnd)
        adj := WinGeom.ApplyBorderMargins(rect, margins)

        ok := DllCall("SetWindowPos",
            "ptr", hwnd,
            "ptr", 0,
            "int", adj.x,
            "int", adj.y,
            "int", adj.w,
            "int", adj.h,
            "uint", this._SWP_NOZORDER | this._SWP_NOACTIVATE,
            "int") != 0

        if (IsObject(opts) && ((opts is Map && opts.Has("maximize") && opts["maximize"]) || (opts.HasOwnProp("maximize") && opts.maximize))) {
            try WinMaximize("ahk_id " hwnd)
        }

        return ok
    }

    ; --------------------------------------------------------
    ; 3. WAITFOR & POINT LOOKUP
    ; --------------------------------------------------------
    static WaitFor(criteria, timeoutMs := 5000) {
        winTitle := this._BuildCriteria(criteria)
        if (winTitle = "")
            return 0

        deadline := A_TickCount + Max(0, timeoutMs)
        loop {
            hwnd := WinExist(winTitle)
            if (hwnd)
                return hwnd
            if (A_TickCount >= deadline)
                return 0
            Sleep(50)
        }
    }

    static GetTopLevelFromPoint(x, y) {
        pt := (Integer(y) << 32) | (Integer(x) & 0xFFFFFFFF)
        hwnd := DllCall("WindowFromPoint", "int64", pt, "ptr")
        if (!hwnd)
            return 0
        root := DllCall("GetAncestor", "ptr", hwnd, "uint", 2, "ptr") ; GA_ROOT
        return root ? root : hwnd
    }

    ; --------------------------------------------------------
    ; 4. METADATA HELPERS
    ; --------------------------------------------------------
    static GetClass(hwnd) {
        try return WinGetClass("ahk_id " hwnd)
        return ""
    }

    static GetExe(hwnd) {
        try return WinGetProcessName("ahk_id " hwnd)
        return ""
    }

    static GetTitle(hwnd) {
        try return WinGetTitle("ahk_id " hwnd)
        return ""
    }

    static _BuildCriteria(criteria) {
        if (criteria is String)
            return criteria
        if !IsObject(criteria)
            return ""

        title := ""
        cls := ""
        exe := ""
        pid := ""

        if (criteria is Map) {
            title := criteria.Has("title") ? criteria["title"] : ""
            cls := criteria.Has("class") ? criteria["class"] : ""
            exe := criteria.Has("exe") ? criteria["exe"] : ""
            pid := criteria.Has("pid") ? criteria["pid"] : ""
        } else {
            title := criteria.HasOwnProp("title") ? criteria.title : ""
            cls := criteria.HasOwnProp("class") ? criteria.class : ""
            exe := criteria.HasOwnProp("exe") ? criteria.exe : ""
            pid := criteria.HasOwnProp("pid") ? criteria.pid : ""
        }

        out := title != "" ? title : ""
        if (cls != "")
            out .= (out != "" ? " " : "") "ahk_class " cls
        if (exe != "")
            out .= (out != "" ? " " : "") "ahk_exe " exe
        if (pid != "")
            out .= (out != "" ? " " : "") "ahk_pid " pid
        return out
    }
}
