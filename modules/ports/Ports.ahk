#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK PORTS MODULE (UI & Actions)
; ============================================================
;
; Displays listening TCP/UDP ports with project attribution,
; preview pane (parent chain + command line), and safe actions
; (kill, kill tree, open folder, copy PID/port, open in browser).
;
; Dependencies:
;   Registry.ahk, Overlay.ahk, ProcInfo.ahk, Collector.ahk, Log.ahk
;
; ============================================================

#Include "Collector.ahk"

class PortsModule extends Module {
    static _CRITICAL_EXES := Map(
        "system", true,
        "smss.exe", true,
        "csrss.exe", true,
        "wininit.exe", true,
        "winlogon.exe", true,
        "services.exe", true,
        "lsass.exe", true,
        "svchost.exe", true,
        "dwm.exe", true
    )

    _confirmKill := true

    __New() {
        this.name := "ports"
        this.title := "Ports"
        this.defaultHotkey := "^!p"
    }

    Init(cfg) {
        if (cfg is Map && cfg.Has("confirm_kill"))
            this._confirmKill := !!cfg["confirm_kill"]
    }

    Invoke(ctx) {
        endpoints := PortsCollector.Collect()
        items := PortsModule.BuildItems(endpoints, this)
        Overlay.Show(
            (q, c) => items,
            ctx,
            {
                placeholder: "Filter by port, process, or project...",
                preview: true
            }
        )
    }

    ; --------------------------------------------------------
    ; PURE FORMATTING & ITEM BUILDING (unit-tested)
    ; --------------------------------------------------------
    static BuildItems(endpoints, modInstance := "") {
        items := []
        if !(endpoints is Array)
            return items

        for idx, ep in endpoints {
            exeLabel := (ep.exe != "") ? ep.exe : ("pid:" ep.pid)
            projLabel := (ep.projectRoot != "") ? ("  ->  " ep.projectRoot) : ""
            title := ":" ep.port "  " exeLabel projLabel
            subtitle := ep.proto " " ep.localAddr "  PID " ep.pid (ep.accessDenied ? "  [access denied]" : "")
            detail := this.FormatDetail(ep)

            actions := [
                {key: "Enter", label: "Kill", run: ((e, m) => (it, c) => PortsModule._ActionKill(e, false, m))(ep, modInstance)},
                {key: "Ctrl+T", label: "Kill Tree", run: ((e, m) => (it, c) => PortsModule._ActionKill(e, true, m))(ep, modInstance)},
                {key: "Ctrl+O", label: "Open Folder", run: ((e) => (it, c) => PortsModule._ActionOpenFolder(e))(ep)},
                {key: "Ctrl+C", label: "Copy PID", run: ((e) => (it, c) => (A_Clipboard := String(e.pid)))(ep)},
                {key: "Ctrl+P", label: "Copy Port", run: ((e) => (it, c) => (A_Clipboard := String(e.port)))(ep)}
            ]
            if InStr(ep.proto, "TCP") {
                actions.Push({key: "Ctrl+B", label: "Open in Browser", run: ((e) => (it, c) => PortsModule._ActionOpenBrowser(e))(ep)})
            }
            if IsObject(modInstance) {
                actions.Push({key: "F5", label: "Refresh", run: ((m) => (it, c) => m.Invoke(c))(modInstance)})
            }

            items.Push(Item({
                id: ep.proto ":" ep.localAddr ":" ep.port ":" ep.pid ":" idx,
                title: title,
                subtitle: subtitle,
                detail: detail,
                tag: ep.proto,
                data: ep,
                actions: actions
            }))
        }
        return items
    }

    static FormatDetail(ep) {
        chainText := "(none)"
        if (ep.HasOwnProp("parentChain") && ep.parentChain is Array && ep.parentChain.Length > 0) {
            chainText := ""
            for i, pName in ep.parentChain
                chainText .= (i > 1 ? " <- " : "") pName
        }

        lines := [
            "Endpoint : " ep.proto " " ep.localAddr ":" ep.port " (" ep.state ")",
            "Process  : " (ep.exe != "" ? ep.exe : "<unknown>") " (PID " ep.pid ")",
            "Project  : " (ep.projectRoot != "" ? ep.projectRoot : "<unresolved>"),
            "CWD      : " (ep.cwd != "" ? ep.cwd : (ep.accessDenied ? "<access denied>" : "<unknown>")),
            "Cmdline  : " (ep.cmdline != "" ? ep.cmdline : (ep.accessDenied ? "<access denied>" : "<unavailable>")),
            "Parents  : " chainText
        ]

        out := ""
        for i, ln in lines
            out .= (i > 1 ? "`r`n" : "") ln
        return out
    }

    static IsCriticalSystemProcess(pid, exe) {
        if (pid <= 4)
            return true
        return this._CRITICAL_EXES.Has(StrLower(String(exe)))
    }

    ; --------------------------------------------------------
    ; ACTIONS
    ; --------------------------------------------------------
    static _ActionKill(ep, tree, modInstance) {
        isCrit := this.IsCriticalSystemProcess(ep.pid, ep.exe)
        confirm := IsObject(modInstance) ? modInstance._confirmKill : true

        if (isCrit) {
            r1 := MsgBox("WARNING: " ep.exe " (PID " ep.pid ") is a critical system process.`nTerminate anyway?", "DevDeck - Critical Process", "YesNo Icon! Default2")
            if (r1 != "Yes")
                return
            r2 := MsgBox("SECOND CONFIRMATION: Killing " ep.exe " (PID " ep.pid ") may crash Windows.`nProceed?", "DevDeck - Confirm Twice", "YesNo IconX Default2")
            if (r2 != "Yes")
                return
        } else if (confirm) {
            mode := tree ? "process tree" : "process"
            r := MsgBox("Kill " mode " " ep.exe " (PID " ep.pid ", port " ep.port ")?", "DevDeck - Confirm Kill", "YesNo Icon? Default2")
            if (r != "Yes")
                return
        }

        ok := ProcInfo.Kill(ep.pid, tree)
        if (!ok) {
            Log.Warn("PortsModule kill failed for PID " ep.pid)
            MsgBox("Could not terminate PID " ep.pid " (access denied or already exited).", "DevDeck", "Icon!")
        }
    }

    static _ActionOpenFolder(ep) {
        dir := (ep.projectRoot != "") ? ep.projectRoot : ep.cwd
        if (dir != "" && DirExist(dir)) {
            try Run('"' dir '"')
        } else {
            MsgBox("No readable folder for PID " ep.pid ".", "DevDeck", "Iconi")
        }
    }

    static _ActionOpenBrowser(ep) {
        host := (ep.localAddr = "0.0.0.0" || ep.localAddr = "::" || ep.localAddr = "::1" || ep.localAddr = "127.0.0.1")
            ? "localhost"
            : ep.localAddr
        try Run("http://" host ":" ep.port)
    }
}
