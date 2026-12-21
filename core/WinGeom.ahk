#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK WIN GEOMETRY HELPERS (Pure logic, no window calls)
; ============================================================
;
; Public interface:
;   WinGeom.ZoneToRect(workRect, zone)
;   WinGeom.ClipToWorkArea(rect, workRect)
;   WinGeom.ApplyBorderMargins(rect, margins)
;   WinGeom.PickMonitor(monitors, index?)
;
; ============================================================

class WinGeom {
    static ZoneToRect(workRect, zone) {
        wl := workRect.left
        wt := workRect.top
        ww := workRect.right - workRect.left
        wh := workRect.bottom - workRect.top

        if IsObject(zone) {
            fx := (zone is Map) ? (zone.Has("x") ? zone["x"] : 0) : (zone.HasOwnProp("x") ? zone.x : 0)
            fy := (zone is Map) ? (zone.Has("y") ? zone["y"] : 0) : (zone.HasOwnProp("y") ? zone.y : 0)
            fw := (zone is Map) ? (zone.Has("w") ? zone["w"] : 1) : (zone.HasOwnProp("w") ? zone.w : 1)
            fh := (zone is Map) ? (zone.Has("h") ? zone["h"] : 1) : (zone.HasOwnProp("h") ? zone.h : 1)

            x := (fx <= 1 && fx >= 0) ? wl + Round(ww * fx) : wl + Round(fx)
            y := (fy <= 1 && fy >= 0) ? wt + Round(wh * fy) : wt + Round(fy)
            w := (fw <= 1 && fw > 0) ? Round(ww * fw) : Round(fw)
            h := (fh <= 1 && fh > 0) ? Round(wh * fh) : Round(fh)
            return this.ClipToWorkArea({x: x, y: y, w: w, h: h}, workRect)
        }

        z := StrLower(String(zone))
        hw := ww // 2
        hh := wh // 2

        switch z {
            case "left":
                return {x: wl, y: wt, w: hw, h: wh}
            case "right":
                return {x: wl + hw, y: wt, w: ww - hw, h: wh}
            case "top":
                return {x: wl, y: wt, w: ww, h: hh}
            case "bottom":
                return {x: wl, y: wt + hh, w: ww, h: wh - hh}
            case "top-left":
                return {x: wl, y: wt, w: hw, h: hh}
            case "top-right":
                return {x: wl + hw, y: wt, w: ww - hw, h: hh}
            case "bottom-left":
                return {x: wl, y: wt + hh, w: hw, h: wh - hh}
            case "bottom-right":
                return {x: wl + hw, y: wt + hh, w: ww - hw, h: wh - hh}
            case "center":
                cw := Round(ww * 0.7)
                ch := Round(wh * 0.75)
                return {x: wl + ((ww - cw) // 2), y: wt + ((wh - ch) // 2), w: cw, h: ch}
            default: ; "full", "maximize", etc.
                return {x: wl, y: wt, w: ww, h: wh}
        }
    }

    static ClipToWorkArea(rect, workRect) {
        maxW := Max(1, workRect.right - workRect.left)
        maxH := Max(1, workRect.bottom - workRect.top)
        w := Min(Max(1, rect.w), maxW)
        h := Min(Max(1, rect.h), maxH)
        x := Max(workRect.left, Min(rect.x, workRect.right - w))
        y := Max(workRect.top, Min(rect.y, workRect.bottom - h))
        return {x: x, y: y, w: w, h: h}
    }

    static ApplyBorderMargins(rect, margins) {
        if !IsObject(margins)
            return {x: rect.x, y: rect.y, w: rect.w, h: rect.h}
        return {
            x: rect.x - margins.left,
            y: rect.y - margins.top,
            w: rect.w + margins.left + margins.right,
            h: rect.h + margins.top + margins.bottom
        }
    }

    static PickMonitor(monitors, index := 1) {
        if !(monitors is Array) || monitors.Length = 0
            return ""
        if (index >= 1 && index <= monitors.Length)
            return monitors[index]
        for m in monitors {
            if (IsObject(m) && m.HasOwnProp("isPrimary") && m.isPrimary)
                return m
        }
        return monitors[1]
    }
}
