#Requires AutoHotkey v2.0

; ============================================================
; P0-08 Registry and Tray Tests
; ============================================================
; Tests: Module registration, ResolveBinding (default, override,
;        disable), StartAll config-driven Init, conflict detection,
;        and dummy "hello" module Invoke.
; ============================================================

#Include "..\core\Registry.ahk"

class _TestDummyModule extends Module {
    initCalled := false
    initCfg := ""
    invokedCount := 0
    lastCtx := ""

    __New(name, title, defaultHotkey) {
        this.name := name
        this.title := title
        this.defaultHotkey := defaultHotkey
    }

    Init(cfg) {
        this.initCalled := true
        this.initCfg := cfg
    }

    Invoke(ctx) {
        this.invokedCount += 1
        this.lastCtx := ctx
    }
}

Test_Registry_RegisterAndLookup() {
    Registry.Clear()
    m := _TestDummyModule("hello", "Hello", "^!h")
    Registry.Register(m)

    Assert.Equal(1, Registry.List().Length, "Register adds module")
    Assert.Equal("Hello", Registry.Get("hello").title, "Get retrieves registered module")
}

Test_Registry_ResolveBindingOverrideAndDisable() {
    m := _TestDummyModule("hello", "Hello", "^!h")

    bDefault := Registry.ResolveBinding(m, Map())
    Assert.True(bDefault.enabled, "Enabled by default")
    Assert.Equal("^!h", bDefault.hotkey, "Uses defaultHotkey when not overridden")

    bOverride := Registry.ResolveBinding(m, Map("hotkey", "^!j"))
    Assert.True(bOverride.enabled, "Enabled with hotkey override")
    Assert.Equal("^!j", bOverride.hotkey, "Config overrides defaultHotkey")

    bDisabledHk := Registry.ResolveBinding(m, Map("hotkey", ""))
    Assert.True(bDisabledHk.enabled, "Module still enabled when hotkey cleared")
    Assert.Equal("", bDisabledHk.hotkey, "Empty hotkey disables binding")

    bDisabled := Registry.ResolveBinding(m, Map("enabled", false))
    Assert.Equal(false, bDisabled.enabled, "Config can disable module")
    Assert.Equal("", bDisabled.hotkey, "Disabled module has no hotkey")
}

Test_Registry_StartAllConfigAndInvoke() {
    Registry.Clear()
    m1 := _TestDummyModule("hello", "Hello", "^!h")
    m2 := _TestDummyModule("disabledMod", "Disabled", "^!d")
    Registry.Register(m1)
    Registry.Register(m2)

    cfg := Map(
        "hello", Map("greeting", "world"),
        "disabledMod", Map("enabled", false)
    )

    Registry.StartAll(cfg, false, false)

    Assert.True(m1.initCalled, "Enabled module Init called")
    Assert.Equal("world", m1.initCfg["greeting"], "Init receives module config subtree")
    Assert.Equal(false, m2.initCalled, "Disabled module Init not called")

    Registry.InvokeModule(m1, {source: "test"})
    Assert.Equal(1, m1.invokedCount, "InvokeModule calls module Invoke")
    Assert.Equal("test", m1.lastCtx.source, "Invoke receives ctx")
    Registry.Clear()
}

Test_Registry_HotkeyConflictDetection() {
    Registry.Clear()
    m1 := _TestDummyModule("mod1", "Mod 1", "^!+F11")
    m2 := _TestDummyModule("mod2", "Mod 2", "^!+F11")
    Registry.Register(m1)
    Registry.Register(m2)

    Registry.StartAll(Map(), true, false)

    conflicts := Registry.Conflicts()
    Assert.Equal(1, conflicts.Length, "Duplicate hotkey records conflict")
    Assert.Equal("mod2", conflicts[1].module, "Second module flagged as conflicting")
    Assert.Equal("^!+F11", conflicts[1].hotkey, "Conflicting hotkey recorded")

    Registry.Clear()
}

; ------------------------------------------------------------
; REGISTRATION
; ------------------------------------------------------------

Test("P0-08 Registry register and lookup", Test_Registry_RegisterAndLookup)
Test("P0-08 Registry ResolveBinding override/disable", Test_Registry_ResolveBindingOverrideAndDisable)
Test("P0-08 Registry StartAll and Invoke", Test_Registry_StartAllConfigAndInvoke)
Test("P0-08 Registry hotkey conflict detection", Test_Registry_HotkeyConflictDetection)
