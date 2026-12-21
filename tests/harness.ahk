
#Requires AutoHotkey v2.0

; DevDeck test harness.
; No external framework required.
;
; Public API:
;   Test(name, fn)
;   Assert.Equal(expected, actual, msg?)
;   Assert.True(cond, msg?)
;   Assert.Throws(fn, msg?)
;   Assert.Deep(expected, actual, msg?)
;
; Harness.RunAll() returns the number of failed tests.

class Assert {
    static Equal(expected, actual, msg := "") {
        if (expected == actual)
            return true

        this._Fail(msg, "expected " this._Show(expected) ", got " this._Show(actual))
    }

    static True(cond, msg := "expected a truthy value") {
        if cond
            return true

        this._Fail(msg, "")
    }

    static Throws(fn, msg := "expected an exception, but none was thrown") {
        try {
            fn.Call()
        } catch {
            return true
        }

        this._Fail(msg, "")
    }

    static Deep(expected, actual, msg := "") {
        if this._DeepEquals(expected, actual)
            return true

        this._Fail(msg, "expected " this._Show(expected) ", got " this._Show(actual))
    }

    static _Fail(msg, detail := "") {
        full := Harness.current != ""
            ? "[" Harness.current "] "
            : ""

        full .= msg != "" ? msg : "Assertion failed"

        if detail != ""
            full .= " (" detail ")"

        Harness.lastError := full
        throw Error(full, -1)
    }

    static _Show(value) {
        if value is Map
            return "Map(" value.Count " entries)"

        if value is Array
            return "Array(" value.Length " items)"

        if value is Object
            return "Object(" ObjOwnPropCount(value) " properties)"

        if Type(value) = "String"
            return '"' value '"'

        if Type(value) = "Integer" || Type(value) = "Float"
            return String(value)

        return Type(value)
    }

    static _DeepEquals(a, b) {
        if a is Map {
            if !(b is Map) || a.Count != b.Count
                return false

            for key, value in a {
                if !b.Has(key)
                    return false

                if !this._DeepEquals(value, b[key])
                    return false
            }

            return true
        }

        if a is Array {
            if !(b is Array) || a.Length != b.Length
                return false

            for index, value in a {
                if !this._DeepEquals(value, b[index])
                    return false
            }

            return true
        }

        if a is Object {
            if !(b is Object)
                return false

            if ObjOwnPropCount(a) != ObjOwnPropCount(b)
                return false

            for key, value in a.OwnProps() {
                if !b.HasOwnProp(key)
                    return false

                if !this._DeepEquals(value, b.%key%)
                    return false
            }

            return true
        }

        return a == b
    }
}

class Harness {
    static tests := []

    ; Index for ordinary, nonnumeric string test names.
    ; Map's default string-key comparison is case-insensitive.
    static nameIndex := Map()

    static filter := ""
    static current := ""
    static lastError := ""
    static loaded := false

    ; Numeric-like strings and non-string names retain
    ; the original equality-based duplicate check.
    static _CanIndexName(name) {
        return Type(name) = "String" && !IsNumber(name)
    }

    static Register(name, fn) {
        if this.loaded
            throw Error("Cannot register tests after execution has started.")

        if !(fn is Func || fn is Closure)
            throw TypeError("Test callback must be callable.")

        ; Fast path for ordinary string test names.
        if this._CanIndexName(name) {
            if this.nameIndex.Has(name)
                throw Error("Duplicate test name: " name)
        } else {
            ; Compatibility path: preserve original AHK
            ; equality semantics for unusual name values.
            for test in this.tests {
                if test["name"] = name
                    throw Error("Duplicate test name: " name)
            }
        }

        ; Preserve original registration order and structure.
        this.tests.Push(Map(
            "name", name,
            "fn", fn
        ))

        ; Update index after successful registration.
        if this._CanIndexName(name)
            this.nameIndex[name] := true
    }

    static RunAll() {
        if this.loaded
            throw Error("Harness.RunAll() cannot be called twice.")

        this.loaded := true

        passed := 0
        failed := 0
        total := 0
        skipped := 0

        startTime := A_TickCount

        for test in this.tests {
            if (this.filter != ""
                && !InStr(test["name"], this.filter, 0)) {
                skipped++
                continue
            }

            total++
            this.current := test["name"]
            this.lastError := ""

            testStart := A_TickCount

            try {
                test["fn"].Call()
                passed++

                duration := A_TickCount - testStart

                FileAppend(
                    "PASS " test["name"]
                    " (" duration " ms)`n",
                    "*"
                )
            } catch as e {
                failed++

                duration := A_TickCount - testStart

                FileAppend(
                    "FAIL " test["name"]
                    " (" duration " ms)`n",
                    "*"
                )

                errorText := this.lastError != ""
                    ? this.lastError
                    : e.Message

                FileAppend("     " errorText "`n", "*")
            }
        }

        totalTime := A_TickCount - startTime

        FileAppend(
            "--------------------------------------------------`n",
            "*"
        )

        FileAppend(
            "Summary: " passed " passed, "
            failed " failed, "
            skipped " skipped"
            " of " this.tests.Length "`n",
            "*"
        )

        FileAppend(
            "Duration: " totalTime " ms`n",
            "*"
        )

        if total = 0 {
            FileAppend("RESULT: NO TESTS EXECUTED`n", "*")
            return 2
        }

        FileAppend(
            failed ? "RESULT: FAIL`n" : "RESULT: PASS`n",
            "*"
        )

        this.current := ""

        return failed
    }
}

; Public registration entry point.
Test(name, fn) {
    Harness.Register(name, fn)
}
