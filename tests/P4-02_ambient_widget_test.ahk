#Requires AutoHotkey v2.0

; ============================================================
; P4-02 Ambient Widget Tests
; ============================================================

#Include "..\modules\gitpulse\AmbientWidget.ahk"

Test_P402_BadgeAndCornerPlacement() {
    stDirty := {branch: "feat/x", staged: 1, unstaged: 2, untracked: 1, ahead: 3, behind: 1}
    badge := AmbientWidget.FormatBadge("C:\code\devdeck", stDirty)
    Assert.True(InStr(badge, "devdeck") > 0, "Includes repo name")
    Assert.True(InStr(badge, "feat/x") > 0, "Includes branch")
    Assert.True(InStr(badge, "*4") > 0, "Includes dirty count")
    Assert.True(InStr(badge, "↑3") > 0 && InStr(badge, "↓1") > 0, "Includes ahead/behind")

    stClean := {branch: "main", staged: 0, unstaged: 0, untracked: 0, ahead: 0, behind: 0}
    Assert.Equal("devdeck  main  clean", AmbientWidget.FormatBadge("C:\code\devdeck", stClean), "Clean badge format")

    work := {left: 0, top: 0, right: 1920, bottom: 1040}
    tr := AmbientWidget.ComputeCornerRect(work, "top-right", 220, 28, 14)
    Assert.Equal(1920 - 220 - 14, tr.x, "top-right x")
    Assert.Equal(14, tr.y, "top-right y")
}

Test("P4-02 AmbientWidget badge & corner placement", Test_P402_BadgeAndCornerPlacement)
