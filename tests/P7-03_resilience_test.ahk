#Requires AutoHotkey v2.0

; ============================================================
; P7-03 RESILIENCE PASS TESTS
; ============================================================

class _BrokenInitModule extends Module {
    __New() {
        this.name := "broken_mod"
        this.title := "Broken"
    }
    Init(cfg) {
        throw Error("Simulated init failure")
    }
}

class _HealthyModule extends Module {
    inited := false
    __New() {
        this.name := "healthy_mod"
        this.title := "Healthy"
    }
    Init(cfg) {
        this.inited := true
    }
    Invoke(ctx) {
        ; Re-entrant call while inside Invoke must be blocked
        reentered := Registry.InvokeModule(this, ctx)
        Assert.True(!reentered, "Re-entrant InvokeModule call must be guarded")
    }
}

Test_P7_03_Resilience() {
    ; 1. TryEnter / Leave guard
    Assert.True(Resilience.TryEnter("k1"))
    Assert.True(!Resilience.TryEnter("k1"), "Second TryEnter while active must return false")
    Resilience.Leave("k1")
    Assert.True(Resilience.TryEnter("k1"), "TryEnter after Leave must succeed")
    Resilience.Leave("k1")

    ; 2. Module init isolation + InvokeModule re-entrancy guard
    Registry.Clear()
    b := _BrokenInitModule()
    h := _HealthyModule()
    Registry.Register(b)
    Registry.Register(h)
    Registry.StartAll(Map(), false, false)
    Assert.True(h.inited, "A throwing module Init() must not prevent subsequent modules from initializing")
    Assert.True(Registry.InvokeModule(h), "Healthy module should invoke cleanly with re-entrancy guard")
    Registry.Clear()

    ; 3. Error handler logging
    before := Resilience.ErrorCount()
    res := Resilience._HandleError(Error("test crash"), "Return", true)
    Assert.Equal(1, res, "Swallow mode should return 1")
    Assert.Equal(before + 1, Resilience.ErrorCount())
}

Test("P7-03: Resilience OnError logging, module isolation & re-entrancy guard", Test_P7_03_Resilience)
