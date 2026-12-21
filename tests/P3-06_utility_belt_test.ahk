#Requires AutoHotkey v2.0

; ============================================================
; P3-06 Utility Belt (Regex, Diff, Cron) Tests
; ============================================================

#Include "..\modules\clipforge\UtilityBelt.ahk"

Test_P306_RegexAndDiff() {
    r := UtilityBelt.RegexTest("\d+", "port 3000 and 8123")
    Assert.Equal("", r.error, "Valid regex has no error")
    Assert.Equal(2, r.matches.Length, "Finds 2 numeric matches")
    Assert.Equal("port [3000] and [8123]", r.highlighted, "Highlights matches")

    bad := UtilityBelt.RegexTest("[unclosed", "abc")
    Assert.True(bad.error != "", "Invalid regex returns error without throwing")

    diff := UtilityBelt.UnifiedDiff("line1`nline2`nline3", "line1`nline2b`nline3")
    Assert.True(InStr(diff, "- line2") > 0, "Diff shows removed line")
    Assert.True(InStr(diff, "+ line2b") > 0, "Diff shows added line")
}

Test_P306_CronExplainerAndRuns() {
    exp := UtilityBelt.ExplainCron("*/15 9-17 * * 1-5")
    Assert.True(InStr(exp, "Minute: */15") > 0, "Explains minute field")

    runs := UtilityBelt.NextCronRuns("0 12 * * *", 3, "20261221100000")
    Assert.Equal(3, runs.Length, "Computes 3 next cron runs")
    Assert.Equal("2026-12-21T12:00:00Z", runs[1], "First run is today 12:00Z")
    Assert.Equal("2026-12-22T12:00:00Z", runs[2], "Second run is next day 12:00Z")
}

Test("P3-06 UtilityBelt Regex & Diff", Test_P306_RegexAndDiff)
Test("P3-06 UtilityBelt Cron explainer & runs", Test_P306_CronExplainerAndRuns)
