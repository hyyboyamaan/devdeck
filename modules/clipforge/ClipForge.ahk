#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK CLIPFORGE MODULE
; ============================================================

#Include "Registry.ahk"
#Include "Detector.ahk"
#Include "transforms\Encoding.ahk"
#Include "transforms\TextOps.ahk"
#Include "transforms\DataFormats.ahk"
#Include "transforms\TypesJwtTime.ahk"
#Include "UtilityBelt.ahk"

class ClipForgeModule extends Module {
    static DEFAULT_MAX_BYTES := 5242880 ; 5 MB

    _maxBytes := 5242880
    _restoreClipboard := true
    _recentIds := []

    __New() {
        this.name := "clipforge"
        this.title := "ClipForge"
        this.defaultHotkey := "^!v"
        ClipForgeModule.EnsureTransformsRegistered()
    }

    static EnsureTransformsRegistered() {
        if (TransformRegistry.All().Length = 0) {
            EncodingTransforms.RegisterAll()
            TextTransforms.RegisterAll()
            DataTransforms.RegisterAll()
            CodeGenTransforms.RegisterAll()
        }
    }

    Init(cfg) {
        if (cfg is Map) {
            if (cfg.Has("max_bytes"))
                this._maxBytes := Integer(cfg["max_bytes"])
            if (cfg.Has("restore_clipboard"))
                this._restoreClipboard := !!cfg["restore_clipboard"]
        }
        TransformRegistry.SyncUserTransformsLoader()
    }

    Invoke(ctx) {
        if !IsObject(ctx)
            ctx := ContextDetect.Capture()

        text := A_Clipboard
        if (text = "") {
            Overlay.Show(
                (q, c) => [
                    Item({id: "empty", title: "Clipboard is empty or non-text", subtitle: "Copy text or open a Utility Belt tool", tag: "info"}),
                    this._UtilityItem("regex", "Open Regex Tester", (*) => UtilityBelt.OpenRegexTester("")),
                    this._UtilityItem("diff", "Open Diff Tool", (*) => UtilityBelt.OpenDiffTool("", "")),
                    this._UtilityItem("cron", "Open Cron Explainer", (*) => UtilityBelt.OpenCronExplainer("*/15 * * * *"))
                ],
                ctx,
                {placeholder: "ClipForge..."}
            )
            return
        }

        if (StrLen(text) * 2 > this._maxBytes) {
            Overlay.Show(
                (q, c) => [Item({id: "too-large", title: "Clipboard exceeds size limit (" Round(this._maxBytes / 1048576, 1) " MB)", subtitle: "Adjust clipforge.max_bytes in config", tag: "guard"})],
                ctx,
                {placeholder: "ClipForge (input too large)..."}
            )
            return
        }

        this._ShowForText(text, [], ctx)
    }

    _ShowForText(text, chainBreadcrumbs, ctx) {
        ClipForgeModule.EnsureTransformsRegistered()
        kinds := Detector.Classify(text)
        topKind := kinds.Length > 0 ? kinds[1].kind : "plain-lines"

        ranked := ClipForgeModule.RankTransforms(TransformRegistry.All(), text, this._recentIds)
        items := []

        for entry in ranked {
            t := entry.transform
            previewRes := (StrLen(text) <= 65536) ? TransformRegistry.SafeRun(t, text) : {text: "(preview skipped for large input)", error: ""}
            detailText := previewRes.error != "" ? ("ERROR: " previewRes.error) : previewRes.text
            tObj := t
            items.Push(Item({
                id: t.id,
                title: t.title,
                subtitle: t.group "  (" Format("{:.2f}", entry.score) ")  " t.description,
                detail: detailText,
                tag: t.group,
                data: t,
                actions: [
                    {key: "Enter", label: "Paste", run: ((tr, txt) => (it, c) => this._ApplyAndPaste(tr, txt, c))(tObj, text)},
                    {key: "Ctrl+C", label: "Copy", run: ((tr, txt) => (it, c) => this._ApplyAndCopy(tr, txt))(tObj, text)},
                    {key: "Ctrl+N", label: "Chain", run: ((tr, txt, bc) => (it, c) => this._ApplyAndChain(tr, txt, bc, c))(tObj, text, chainBreadcrumbs)}
                ]
            }))
        }

        items.Push(this._UtilityItem("regex", "Regex Tester (Utility Belt)", ((txt) => (*) => UtilityBelt.OpenRegexTester(txt))(text)))
        items.Push(this._UtilityItem("diff", "Unified Diff (Utility Belt)", ((txt) => (*) => UtilityBelt.OpenDiffTool(txt, ""))(text)))
        items.Push(this._UtilityItem("cron", "Cron Explainer (Utility Belt)", (*) => UtilityBelt.OpenCronExplainer("*/15 * * * *")))

        bcStr := this._FormatBreadcrumb(chainBreadcrumbs)
        ph := bcStr != "" ? ("Chain: " bcStr " -> ...") : ("ClipForge [" topKind "]...")
        Overlay.Show((q, c) => items, ctx, {placeholder: ph, preview: true})
    }

    _UtilityItem(id, title, openFn) {
        return Item({
            id: "util:" id,
            title: title,
            subtitle: "Interactive utility panel",
            tag: "tool",
            actions: [{key: "Enter", label: "Open", run: (it, c) => openFn.Call()}]
        })
    }

    ; --------------------------------------------------------
    ; PURE RANKING & CHAINING (unit-tested)
    ; --------------------------------------------------------
    static RankTransforms(transforms, text, recentIds := "") {
        recentRank := Map()
        if (recentIds is Array) {
            for i, id in recentIds
                recentRank[id] := i
        }

        scored := []
        for idx, t in transforms {
            s := TransformRegistry.SafeAccepts(t, text)
            rRank := recentRank.Has(t.id) ? recentRank[t.id] : 999999
            scored.Push({transform: t, score: s, recent: rRank, idx: idx})
        }

        i := 2
        while (i <= scored.Length) {
            cur := scored[i]
            j := i - 1
            while (j >= 1 && ClipForgeModule._CompareRanked(cur, scored[j]) < 0) {
                scored[j + 1] := scored[j]
                j -= 1
            }
            scored[j + 1] := cur
            i += 1
        }
        return scored
    }

    static _CompareRanked(a, b) {
        if (a.score != b.score)
            return (a.score > b.score) ? -1 : 1
        if (a.recent != b.recent)
            return a.recent - b.recent
        return a.idx - b.idx
    }

    static RunChain(text, transformIds) {
        cur := text
        bc := []
        for id in transformIds {
            t := TransformRegistry.Get(id)
            if !IsObject(t)
                return {text: "", breadcrumb: bc, error: "Unknown transform: " id}
            res := TransformRegistry.SafeRun(t, cur)
            if (res.error != "")
                return {text: "", breadcrumb: bc, error: res.error}
            cur := res.text
            bc.Push(id)
        }
        return {text: cur, breadcrumb: bc, error: ""}
    }

    _FormatBreadcrumb(bc) {
        out := ""
        for i, id in bc
            out .= (i > 1 ? " -> " : "") id
        return out
    }

    _RecordRecent(id) {
        next := [id]
        for r in this._recentIds {
            if (r != id && next.Length < 20)
                next.Push(r)
        }
        this._recentIds := next
    }

    _ApplyAndCopy(t, text) {
        res := TransformRegistry.SafeRun(t, text)
        if (res.error != "") {
            MsgBox("Transform error: " res.error, "ClipForge", "Icon!")
            return
        }
        this._RecordRecent(t.id)
        A_Clipboard := res.text
    }

    _ApplyAndPaste(t, text, ctx) {
        res := TransformRegistry.SafeRun(t, text)
        if (res.error != "") {
            MsgBox("Transform error: " res.error, "ClipForge", "Icon!")
            return
        }
        this._RecordRecent(t.id)
        saved := this._restoreClipboard ? ClipboardAll() : ""
        try {
            A_Clipboard := res.text
            ClipWait(1)
            if (IsObject(ctx) && ctx.hwnd && DllCall("IsWindow", "ptr", ctx.hwnd, "int"))
                WinActivate("ahk_id " ctx.hwnd)
            Send("^v")
            Sleep(80)
        } finally {
            if (this._restoreClipboard)
                A_Clipboard := saved
        }
    }

    _ApplyAndChain(t, text, chainBreadcrumbs, ctx) {
        res := TransformRegistry.SafeRun(t, text)
        if (res.error != "") {
            MsgBox("Transform error: " res.error, "ClipForge", "Icon!")
            return
        }
        this._RecordRecent(t.id)
        nextBc := []
        for b in chainBreadcrumbs
            nextBc.Push(b)
        nextBc.Push(t.id)
        this._ShowForText(res.text, nextBc, ctx)
    }
}
