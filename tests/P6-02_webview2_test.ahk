#Requires AutoHotkey v2.0

; ============================================================
; P6-02 WEBVIEW2 HOST, SANITIZATION & FALLBACK TESTS
; ============================================================

Test_P6_02_SanitizationAndFallback() {
    rt := WebViewHost.CheckRuntime()
    Assert.True(rt.HasOwnProp("runtimeInstalled") && rt.HasOwnProp("message"), "CheckRuntime should return structured status")

    dirtyHtml := '<h1>Title</h1><script>alert(1)</script><a href="javascript:evil()" onclick="hack()">link</a><p>Hello &amp; world</p>'
    clean := WebViewHost.SanitizeHtml(dirtyHtml)
    Assert.True(!InStr(clean, "<script"), "Script tags must be stripped")
    Assert.True(!InStr(clean, "onclick="), "Inline event handlers must be stripped")
    Assert.True(!InStr(clean, "javascript:"), "javascript: URLs must be neutralized")

    themed := WebViewHost.BuildThemedDocument("<p>Doc</p>", true)
    Assert.True(InStr(themed, "#1e1e1e") > 0, "Dark theme CSS should be injected")

    plain := WebViewHost.HtmlToPlainText(dirtyHtml)
    Assert.True(InStr(plain, "Title") > 0 && InStr(plain, "Hello & world") > 0, "Plain-text fallback should decode entities and strip tags")

    Assert.True(WebViewHost.ShouldOpenExternally("https://developer.mozilla.org/en-US/", false), "External https links should open externally by default")
    Assert.True(!WebViewHost.ShouldOpenExternally("https://developer.mozilla.org/en-US/", true), "When allowRemote=true, https links may load in host")
}

Test("P6-02: WebViewHost runtime check, HTML sanitization, theme CSS & plain-text fallback", Test_P6_02_SanitizationAndFallback)
