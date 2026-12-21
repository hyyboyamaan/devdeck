#Requires AutoHotkey v2.0

; ============================================================
; P0-06 Fuzzy Matcher Tests
; ============================================================
; Tests: Score, Filter, ranking bonuses (word-start, camelCase,
;        path separators, consecutive, smart-case), multi-field
;        weighting, and 5k-item < 50 ms performance benchmark.
; ============================================================

#Include "..\core\Fuzzy.ahk"

Test_Fuzzy_BasicMatchAndMiss() {
    Assert.True(Fuzzy.Score("abc", "abcdef") >= 0, "Prefix matches")
    Assert.True(Fuzzy.Score("ace", "abcdef") >= 0, "Subsequence matches")
    Assert.Equal(-1, Fuzzy.Score("aec", "abcdef"), "Out-of-order returns -1")
    Assert.Equal(-1, Fuzzy.Score("xyz", "abc"), "Missing chars return -1")
    Assert.Equal(0, Fuzzy.Score("", "anything"), "Empty query returns 0")
    Assert.Equal(-1, Fuzzy.Score("a", ""), "Empty text returns -1")
}

Test_Fuzzy_RankingNpd() {
    items := ["npm prune --dry", "npm run dev", "node print debug"]
    filtered := Fuzzy.Filter("npd", items)

    Assert.Equal(3, filtered.Length, "All three match npd")
    Assert.Equal("npm run dev", filtered[1], "npd ranks 'npm run dev' above 'npm prune --dry'")
}

Test_Fuzzy_WordStartAndCamelCase() {
    sCamel := Fuzzy.Score("fb", "fooBar")
    sMid := Fuzzy.Score("fb", "afobaz")
    Assert.True(sCamel > sMid, "camelCase boundary ranks above mid-word")

    sPath := Fuzzy.Score("ut", "src/utils/test.ahk")
    sNoPath := Fuzzy.Score("ut", "xuxtxyz")
    Assert.True(sPath > sNoPath, "Path separator boundary ranks above mid-word")

    sConsec := Fuzzy.Score("git", "git status")
    sSpread := Fuzzy.Score("git", "g_i_t_status")
    Assert.True(sConsec > sSpread, "Consecutive match ranks above spread match")
}

Test_Fuzzy_SmartCase() {
    Assert.True(Fuzzy.Score("foo", "FooBar") >= 0, "Lowercase query matches uppercase")
    Assert.Equal(-1, Fuzzy.Score("Foo", "foobar"), "Uppercase query is case-sensitive")
    Assert.True(Fuzzy.Score("Foo", "FooBar") >= 0, "Uppercase query matches exact case")
}

Test_Fuzzy_MultiFieldWeighting() {
    items := [
        {title: "Settings", subtitle: "Configure npm run dev"},
        {title: "npm run dev", subtitle: "Start dev server"}
    ]
    filtered := Fuzzy.Filter("npd", items)
    Assert.Equal(2, filtered.Length, "Both multi-field items match")
    Assert.Equal("npm run dev", filtered[1].title, "Title match ranks above subtitle-only match")
}

Test_Fuzzy_EmptyQueryPreservesAll() {
    items := ["alpha", "beta", "gamma"]
    filtered := Fuzzy.Filter("", items)
    Assert.Equal(3, filtered.Length, "Empty query returns all items")
    Assert.Equal("alpha", filtered[1], "Order preserved on empty query")
}

Test_Fuzzy_Benchmark5k() {
    items := []
    loop 5000 {
        switch Mod(A_Index, 5) {
            case 0: items.Push("src/core/module_" A_Index ".ahk")
            case 1: items.Push("npm run build_" A_Index)
            case 2: items.Push("git checkout feature-" A_Index)
            case 3: items.Push("docker compose up service_" A_Index)
            default: items.Push("python manage.py runserver " A_Index)
        }
    }

    t0 := A_TickCount
    res := Fuzzy.Filter("ncb", items)
    elapsed := A_TickCount - t0

    Assert.True(res.Length = 0, "Non-matching 5k filter returns 0")
    Assert.True(elapsed < 50, "5k non-matching filter under 50 ms (was " elapsed " ms)")

    t1 := A_TickCount
    res2 := Fuzzy.Filter("scm", items)
    elapsed2 := A_TickCount - t1

    Assert.True(res2.Length = 1000, "Matching 5k filter finds all 1000 matches (got " res2.Length ")")
    Assert.True(elapsed2 < 50, "5k matching filter under 50 ms (was " elapsed2 " ms)")
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-06 Fuzzy basic match and miss", Test_Fuzzy_BasicMatchAndMiss)
Test("P0-06 Fuzzy ranking npd", Test_Fuzzy_RankingNpd)
Test("P0-06 Fuzzy word-start and camelCase", Test_Fuzzy_WordStartAndCamelCase)
Test("P0-06 Fuzzy smart-case", Test_Fuzzy_SmartCase)
Test("P0-06 Fuzzy multi-field weighting", Test_Fuzzy_MultiFieldWeighting)
Test("P0-06 Fuzzy empty query", Test_Fuzzy_EmptyQueryPreservesAll)
Test("P0-06 Fuzzy 5k benchmark < 50ms", Test_Fuzzy_Benchmark5k)
