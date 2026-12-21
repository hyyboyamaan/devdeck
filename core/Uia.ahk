#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK UIA WRAPPER (Isolated COM IUIAutomation)
; ============================================================
;
; Isolates UI Automation calls behind a strict time budget
; (~150 ms) so busy applications never stall the UI thread.
;
; Public interface:
;   Uia.GetSelectedTabTitle(hwnd, budgetMs := 150) -> String
;
; ============================================================

class Uia {
    static _CLSID_CUIAutomation := "{FF48DBA4-60EF-4201-AA87-54103EEF594E}"
    static _IID_IUIAutomation := "{30CBE57D-D9D0-452A-AB13-7AC5AC4825EE}"
    static _uia := 0

    static GetSelectedTabTitle(hwnd, budgetMs := 150) {
        if (!hwnd || !DllCall("IsWindow", "ptr", hwnd, "int"))
            return ""

        deadline := A_TickCount + Max(10, budgetMs)
        try {
            uia := this._GetClient()
            if (!uia)
                return ""

            root := 0
            ; IUIAutomation::ElementFromHandle (vtable 6)
            hr := ComCall(6, uia, "ptr", hwnd, "ptr*", &root, "int")
            if (hr != 0 || !root)
                return ""

            try {
                if (A_TickCount >= deadline)
                    return ""

                ; CreatePropertyCondition(UIA_ControlTypePropertyId=30003, UIA_TabItemControlTypeId=50019)
                cond := 0
                var := Buffer(24, 0)
                NumPut("ushort", 3, var, 0)       ; VT_I4
                NumPut("int", 50019, var, 8)     ; UIA_TabItemControlTypeId
                ; Copy VARIANT by value on x64 via ptr? ComCall accepts ptr for VARIANT* or 16-byte struct;
                ; use CreateTrueCondition + manual check or PropertyCondition via IDispatch?
                ; Actually IUIAutomation::CreatePropertyCondition takes VARIANT by value!
                ; To avoid ABI VARIANT-by-value differences, use TreeWalker or FindAll with TrueCondition on Tab control.
                ; Even simpler and 100% ABI-safe: CreateTrueCondition (vtable 21) -> FindAll(TreeScope_Descendants=4).
                hr2 := ComCall(21, uia, "ptr*", &cond, "int")
                if (hr2 != 0 || !cond)
                    return ""

                try {
                    arr := 0
                    ; IUIAutomationElement::FindAll (vtable 6: TreeScope_Descendants = 4)
                    hr3 := ComCall(6, root, "int", 4, "ptr", cond, "ptr*", &arr, "int")
                    if (hr3 != 0 || !arr)
                        return ""

                    try {
                        len := 0
                        ComCall(3, arr, "int*", &len, "int") ; get_Length
                        limit := Min(len, 64)
                        loop limit {
                            if (A_TickCount >= deadline) {
                                Log.Warn("Uia.GetSelectedTabTitle exceeded budget (" budgetMs " ms)")
                                return ""
                            }
                            el := 0
                            ComCall(4, arr, "int", A_Index - 1, "ptr*", &el, "int") ; GetElement
                            if (!el)
                                continue
                            try {
                                ctrlType := 0
                                ComCall(21, el, "int*", &ctrlType, "int") ; get_CurrentControlType
                                if (ctrlType != 50019) ; UIA_TabItemControlTypeId
                                    continue

                                ; Check UIA_SelectionItemIsSelectedPropertyId (30079) via GetCurrentPropertyValue (vtable 10)
                                val := Buffer(24, 0)
                                ComCall(10, el, "int", 30079, "ptr", val.Ptr, "int")
                                vt := NumGet(val, 0, "ushort")
                                isSel := (vt = 11) ? (NumGet(val, 8, "short") != 0) : false
                                DllCall("oleaut32\VariantClear", "ptr", val.Ptr)

                                if (isSel) {
                                    bstr := 0
                                    ComCall(23, el, "ptr*", &bstr, "int") ; get_CurrentName
                                    if (bstr) {
                                        name := StrGet(bstr, "UTF-16")
                                        DllCall("oleaut32\SysFreeString", "ptr", bstr)
                                        return name
                                    }
                                }
                            } finally {
                                ObjRelease(el)
                            }
                        }
                    } finally {
                        ObjRelease(arr)
                    }
                } finally {
                    ObjRelease(cond)
                }
            } finally {
                ObjRelease(root)
            }
        } catch as e {
            Log.Warn("Uia.GetSelectedTabTitle failed", e.Message)
        }
        return ""
    }

    static _GetClient() {
        if (!this._uia) {
            this._uia := ComObject(this._CLSID_CUIAutomation, this._IID_IUIAutomation)
        }
        return this._uia
    }
}
