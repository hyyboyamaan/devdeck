#Requires AutoHotkey v2.0

; ============================================================
; P3-07 ClipForge Module & Chaining Tests
; ============================================================

#Include "..\modules\clipforge\ClipForge.ahk"

Test_P307_RunChainAndRanking() {
    TransformRegistry.Clear()
    ClipForgeModule.EnsureTransformsRegistered()

    ; Chain: base64 -> json-pretty
    b64 := EncodingTransforms.Base64Encode('{"a":1,"b":2}')
    chain := ClipForgeModule.RunChain(b64, ["b64-decode", "json-pretty"])
    Assert.Equal("", chain.error, "Chain completes without error")
    Assert.Equal(2, chain.breadcrumb.Length, "Chain records 2 breadcrumb steps")
    Assert.True(InStr(chain.text, '"a"') > 0 && InStr(chain.text, "`n") > 0, "Chain decoded base64 and prettified JSON")

    ranked := ClipForgeModule.RankTransforms(TransformRegistry.All(), '{"a":1}', ["json-minify"])
    Assert.True(ranked.Length > 10, "Ranks all registered transforms")
    Assert.Equal("json-pretty", ranked[1].transform.id, "Highest confidence transform ranks first")
}

Test("P3-07 ClipForge RunChain & RankTransforms", Test_P307_RunChainAndRanking)
