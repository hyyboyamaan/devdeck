#Requires AutoHotkey v2.0

; ============================================================
; P5-06 LOGTAIL UI, FILTERING & 50K BENCHMARK TESTS
; ============================================================

Test_P5_06_FilteringAndMerge() {
    s1 := {source: "api", lines: [
        {text: "2026-12-21 10:00:01 INFO started"},
        {text: "2026-12-21 10:00:05 ERROR db timeout"}
    ]}
    s2 := {source: "worker", lines: [
        {text: "2026-12-21 10:00:03 WARN retry 1"}
    ]}
    merged := LogFilter.MergeSources([s1, s2])
    Assert.Equal(3, merged.Length)
    Assert.Equal("api", merged[1].source)
    Assert.Equal("worker", merged[2].source, "Merged sources should sort by timestamp")
    Assert.Equal("ERROR", merged[3].level)

    ; Regex + invalid regex + invert
    rOk := LogFilter.FilterLines(merged, "timeout|retry", {regex: true})
    Assert.True(rOk.ok)
    Assert.Equal(2, rOk.lines.Length)

    rInv := LogFilter.FilterLines(merged, "ERROR", {invert: true})
    Assert.Equal(2, rInv.lines.Length)

    rBad := LogFilter.FilterLines(merged, "[unclosed", {regex: true})
    Assert.True(!rBad.ok)
    Assert.True(InStr(rBad.error, "Invalid regex") > 0)

    ; Timestamp jump
    idx := LogFilter.JumpToTimestamp(merged, "2026-12-21 10:00:03")
    Assert.Equal(2, idx)
}

Test_P5_06_50kBenchmark() {
    lines := []
    i := 1
    while (i <= 50000) {
        lines.Push({text: (Mod(i, 100) = 0 ? "2026-12-21 12:00:00 ERROR failure " i : "2026-12-21 12:00:00 INFO ok " i)})
        i++
    }
    t0 := A_TickCount
    res := LogFilter.FilterLines(lines, "ERROR")
    dt := A_TickCount - t0
    Assert.True(res.ok)
    Assert.Equal(500, res.lines.Length)
    Assert.True(dt < 2000, "50k line filter should complete quickly (took " dt " ms)")
}

Test("P5-06: LogFilter level detection, regex, invert, merge & timestamp jump", Test_P5_06_FilteringAndMerge)
Test("P5-06: LogFilter 50k lines benchmark", Test_P5_06_50kBenchmark)
