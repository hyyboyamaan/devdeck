#Requires AutoHotkey v2.0

; ============================================================
; P0-07 Overlay Shell Unit Tests
; ============================================================
; Tests pure logic in Overlay: Item construction, FilterItems
; (capping + truncation), NextIndex clamping, FormatFooter,
; and CenterRect monitor-workarea centering.
; ============================================================

#Include "..\core\Fuzzy.ahk"
#Include "..\core\Overlay.ahk"

Test_Overlay_ItemConstruction() {
    it := Item({
        id: "1",
        title: "npm run dev",
        subtitle: "Start dev server",
        detail: "Full command: npm run dev",
        tag: "npm",
        data: {script: "dev"},
        actions: [{key: "Enter", label: "Run", run: (*) => 0}]
    })

    Assert.Equal("1", it.id, "Item id set")
    Assert.Equal("npm run dev", it.title, "Item title set")
    Assert.Equal("Start dev server", it.subtitle, "Item subtitle set")
    Assert.Equal("npm", it.tag, "Item tag set")
    Assert.Equal(1, it.actions.Length, "Item actions set")
}

Test_Overlay_FilterItemsAndTruncation() {
    items := []
    loop 300 {
        items.Push(Item({
            id: String(A_Index),
            title: "command_" A_Index,
            subtitle: "desc_" A_Index
        }))
    }

    res := Overlay.FilterItems("command", items, 200)
    Assert.Equal(200, res.visible.Length, "FilterItems caps visible rows at 200")
    Assert.Equal(300, res.total, "FilterItems reports total matches")
    Assert.Equal(100, res.truncated, "FilterItems reports truncated count")
}

Test_Overlay_NextIndexClamping() {
    Assert.Equal(0, Overlay.NextIndex(1, 1, 0), "Empty list returns 0")
    Assert.Equal(1, Overlay.NextIndex(1, -1, 10), "Clamps at top")
    Assert.Equal(10, Overlay.NextIndex(9, 5, 10), "Clamps at bottom")
    Assert.Equal(4, Overlay.NextIndex(3, 1, 10), "Moves down by 1")
}

Test_Overlay_FormatFooter() {
    it := Item({
        id: "1",
        title: "kill",
        actions: [
            {key: "Enter", label: "Run", run: (*) => 0},
            {key: "Del", label: "Kill", run: (*) => 0}
        ]
    })

    footer := Overlay.FormatFooter(it)
    Assert.True(InStr(footer, "Enter: Run") > 0, "Footer includes default action")
    Assert.True(InStr(footer, "Del: Kill") > 0, "Footer includes secondary action")
    Assert.True(InStr(footer, "Ctrl+K: Actions") > 0, "Footer includes Ctrl+K hint")
    Assert.True(InStr(footer, "Esc: Close") > 0, "Footer includes Esc hint")
}

Test_Overlay_CenterRect() {
    work := {left: 1920, top: 0, right: 3840, bottom: 1040}
    r := Overlay.CenterRect(work, 720, 460)
    Assert.Equal(1920 + ((1920 - 720) // 2), r.x, "Centers horizontally on second monitor")
    Assert.Equal((1040 - 460) // 2, r.y, "Centers vertically in work area")
    Assert.Equal(720, r.w, "Width preserved")
    Assert.Equal(460, r.h, "Height preserved")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-07 Overlay Item construction", Test_Overlay_ItemConstruction)
Test("P0-07 Overlay FilterItems capping", Test_Overlay_FilterItemsAndTruncation)
Test("P0-07 Overlay NextIndex clamping", Test_Overlay_NextIndexClamping)
Test("P0-07 Overlay FormatFooter", Test_Overlay_FormatFooter)
Test("P0-07 Overlay CenterRect", Test_Overlay_CenterRect)
