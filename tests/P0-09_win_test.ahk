#Requires AutoHotkey v2.0

; ============================================================
; P0-09 Win & WinGeom Tests
; ============================================================
; Tests: pure geometry (ZoneToRect, ClipToWorkArea,
;        ApplyBorderMargins, PickMonitor) + live Monitors().
; ============================================================

#Include "..\core\Win.ahk"

Test_WinGeom_Zones() {
    work := {left: 0, top: 0, right: 1920, bottom: 1040}

    l := WinGeom.ZoneToRect(work, "left")
    Assert.Equal(0, l.x, "left zone x")
    Assert.Equal(960, l.w, "left zone width")
    Assert.Equal(1040, l.h, "left zone height")

    r := WinGeom.ZoneToRect(work, "right")
    Assert.Equal(960, r.x, "right zone x")
    Assert.Equal(960, r.w, "right zone width")

    br := WinGeom.ZoneToRect(work, "bottom-right")
    Assert.Equal(960, br.x, "bottom-right x")
    Assert.Equal(520, br.y, "bottom-right y")
    Assert.Equal(960, br.w, "bottom-right w")
    Assert.Equal(520, br.h, "bottom-right h")

    frac := WinGeom.ZoneToRect(work, {x: 0.25, y: 0.25, w: 0.5, h: 0.5})
    Assert.Equal(480, frac.x, "fractional x")
    Assert.Equal(260, frac.y, "fractional y")
    Assert.Equal(960, frac.w, "fractional w")
    Assert.Equal(520, frac.h, "fractional h")
}

Test_WinGeom_ClipToWorkArea() {
    work := {left: 1920, top: 0, right: 3840, bottom: 1040}
    clipped := WinGeom.ClipToWorkArea({x: 3500, y: -50, w: 600, h: 1200}, work)

    Assert.Equal(3840 - 600, clipped.x, "Clamps right edge into work area")
    Assert.Equal(0, clipped.y, "Clamps top edge into work area")
    Assert.Equal(600, clipped.w, "Width fits")
    Assert.Equal(1040, clipped.h, "Height clamped to work area height")
}

Test_WinGeom_ApplyBorderMargins() {
    target := {x: 100, y: 50, w: 800, h: 600}
    margins := {left: 7, top: 0, right: 7, bottom: 7}
    adj := WinGeom.ApplyBorderMargins(target, margins)

    Assert.Equal(93, adj.x, "Expands left by invisible border")
    Assert.Equal(50, adj.y, "Preserves top when top margin is 0")
    Assert.Equal(814, adj.w, "Expands width by left+right margins")
    Assert.Equal(607, adj.h, "Expands height by top+bottom margins")
}

Test_WinGeom_PickMonitor() {
    mons := [
        {index: 1, isPrimary: false},
        {index: 2, isPrimary: true}
    ]
    Assert.Equal(1, WinGeom.PickMonitor(mons, 1).index, "Picks valid index")
    Assert.Equal(2, WinGeom.PickMonitor(mons, 99).index, "Falls back to primary monitor")
    Assert.Equal("", WinGeom.PickMonitor([], 1), "Empty array returns empty")
}

Test_Win_MonitorsLive() {
    mons := Win.Monitors()
    Assert.True(mons.Length >= 1, "Monitors returns at least one monitor")
    Assert.True(mons[1].dpi >= 96, "Monitor DPI is valid (>= 96)")
    Assert.True(mons[1].work.right > mons[1].work.left, "Monitor work area has positive width")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-09 WinGeom zones", Test_WinGeom_Zones)
Test("P0-09 WinGeom ClipToWorkArea", Test_WinGeom_ClipToWorkArea)
Test("P0-09 WinGeom ApplyBorderMargins", Test_WinGeom_ApplyBorderMargins)
Test("P0-09 WinGeom PickMonitor", Test_WinGeom_PickMonitor)
Test("P0-09 Win Monitors live", Test_Win_MonitorsLive)
