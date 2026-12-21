#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK WORKSPACE - MODEL, SCHEMA VALIDATION & GEOMETRY (P4-05)
; ============================================================

class WorkspaceConfig {
    static _VALID_TYPES := Map(
        "run", true,
        "terminal", true,
        "editor", true,
        "browser", true,
        "url", true,
        "docker", true
    )

    static _ZONE_ALIASES := Map(
        "left-half", "left",
        "right-half", "right",
        "top-half", "top",
        "bottom-half", "bottom",
        "left", "left",
        "right", "right",
        "top", "top",
        "bottom", "bottom",
        "top-left", "top-left",
        "top-right", "top-right",
        "bottom-left", "bottom-left",
        "bottom-right", "bottom-right",
        "center", "center",
        "full", "full",
        "maximize", "full"
    )

    static LoadFromProject(projectRoot) {
        cfg := Config.ForProject(projectRoot)
        if !(cfg is Map) || !cfg.Has("workspace")
            return {ok: true, errors: [], profiles: Map(), steps: []}
        return this.Validate(cfg["workspace"])
    }

    static Validate(wsCfg) {
        errors := []
        profiles := Map()
        defaultSteps := []

        if !(wsCfg is Map) && !IsObject(wsCfg) {
            return {ok: false, errors: ["'workspace' must be an object or map"], profiles: profiles, steps: defaultSteps}
        }

        hasSteps := (wsCfg is Map) ? wsCfg.Has("steps") : wsCfg.HasOwnProp("steps")
        if (hasSteps) {
            rawSteps := (wsCfg is Map) ? wsCfg["steps"] : wsCfg.steps
            res := this._ValidateStepsArray(rawSteps, "workspace.steps")
            for e in res.errors
                errors.Push(e)
            defaultSteps := res.steps
            profiles["default"] := defaultSteps
        }

        hasProfiles := (wsCfg is Map) ? wsCfg.Has("profiles") : wsCfg.HasOwnProp("profiles")
        if (hasProfiles) {
            rawProfiles := (wsCfg is Map) ? wsCfg["profiles"] : wsCfg.profiles
            if (rawProfiles is Map) {
                for name, pObj in rawProfiles {
                    pSteps := (pObj is Map && pObj.Has("steps")) ? pObj["steps"] : pObj
                    res := this._ValidateStepsArray(pSteps, "workspace.profiles." name)
                    for e in res.errors
                        errors.Push(e)
                    profiles[name] := res.steps
                    if (defaultSteps.Length = 0)
                        defaultSteps := res.steps
                }
            } else {
                errors.Push("'workspace.profiles' must be an object/map of profile names")
            }
        }

        if (!hasSteps && !hasProfiles) {
            errors.Push("'workspace' must define 'steps' (array) or 'profiles' (map)")
        }

        return {ok: errors.Length = 0, errors: errors, profiles: profiles, steps: defaultSteps}
    }

    static _ValidateStepsArray(rawSteps, ctxName) {
        errors := []
        steps := []
        if !(rawSteps is Array) {
            errors.Push(ctxName " must be an array")
            return {errors: errors, steps: steps}
        }

        for idx, s in rawSteps {
            prefix := ctxName "[" idx "]"
            if !(s is Map) && !IsObject(s) {
                errors.Push(prefix " must be an object")
                continue
            }

            stepType := StrLower(Trim(this._Get(s, "type", "")))
            if (stepType = "" || !this._VALID_TYPES.Has(stepType)) {
                errors.Push(prefix ".type must be one of: run, terminal, editor, browser, url, docker (got '" stepType "')")
                continue
            }

            cmd := this._Get(s, "command", "")
            path := this._Get(s, "path", "")
            url := this._Get(s, "url", "")
            cwd := this._Get(s, "cwd", "")
            delay := this._Get(s, "delay", 0)

            if (stepType = "run" || stepType = "docker") && cmd = "" {
                errors.Push(prefix " (type=" stepType ") requires 'command'")
            } else if (stepType = "url" || stepType = "browser") && url = "" && path = "" {
                errors.Push(prefix " (type=" stepType ") requires 'url' or 'path'")
            } else if (stepType = "editor") && path = "" && cwd = "" && cmd = "" {
                errors.Push(prefix " (type=editor) requires 'path', 'cwd', or 'command'")
            }

            if !(delay is Number) || delay < 0 {
                errors.Push(prefix ".delay must be a non-negative number")
                delay := 0
            }

            waitRaw := this._Get(s, "wait", "")
            waitNorm := ""
            if IsObject(waitRaw) {
                wExe := this._Get(waitRaw, "exe", "")
                wClass := this._Get(waitRaw, "class", "")
                wTitle := this._Get(waitRaw, "title", "")
                wTimeout := this._Get(waitRaw, "timeoutMs", 10000)
                if (wExe = "" && wClass = "" && wTitle = "")
                    errors.Push(prefix ".wait must specify at least one of 'exe', 'class', or 'title'")
                waitNorm := {exe: wExe, class: wClass, title: wTitle, timeoutMs: Max(100, Integer(wTimeout))}
            }

            placeRaw := this._Get(s, "place", "")
            placeNorm := ""
            if IsObject(placeRaw) {
                mon := this._Get(placeRaw, "monitor", "primary")
                zone := this._Get(placeRaw, "zone", "full")
                if !IsObject(zone) {
                    zKey := StrLower(Trim(String(zone)))
                    if !this._ZONE_ALIASES.Has(zKey)
                        errors.Push(prefix ".place.zone '" zone "' is not a valid zone name")
                } else {
                    zx := this._Get(zone, "x", 0)
                    zy := this._Get(zone, "y", 0)
                    zw := this._Get(zone, "w", 100)
                    zh := this._Get(zone, "h", 100)
                    if !(zx is Number) || !(zy is Number) || !(zw is Number) || !(zh is Number) || zw <= 0 || zh <= 0 {
                        errors.Push(prefix ".place.zone object must have numeric x, y, w > 0, h > 0")
                    }
                }
                placeNorm := {monitor: mon, zone: zone}
            }

            steps.Push({
                type: stepType,
                command: cmd,
                path: path,
                url: url,
                cwd: cwd,
                delay: Integer(delay),
                wait: waitNorm,
                place: placeNorm
            })
        }
        return {errors: errors, steps: steps}
    }

    static ZoneToRect(workRect, zone) {
        if IsObject(zone) {
            fx := Number(this._Get(zone, "x", 0))
            fy := Number(this._Get(zone, "y", 0))
            fw := Number(this._Get(zone, "w", 100))
            fh := Number(this._Get(zone, "h", 100))
            ; Convert percentage (0..100) to 0..1 fraction for WinGeom
            if (fx > 1 || fy > 1 || fw > 1 || fh > 1) {
                fx := fx / 100.0
                fy := fy / 100.0
                fw := fw / 100.0
                fh := fh / 100.0
            }
            return WinGeom.ZoneToRect(workRect, {x: fx, y: fy, w: fw, h: fh})
        }

        zKey := StrLower(Trim(String(zone)))
        mapped := this._ZONE_ALIASES.Has(zKey) ? this._ZONE_ALIASES[zKey] : zKey
        return WinGeom.ZoneToRect(workRect, mapped)
    }

    static SelectMonitor(monitors, spec := "primary") {
        if !(monitors is Array) || monitors.Length = 0
            return ""

        if (spec is Number) {
            idx := Integer(spec)
            if (idx >= 1 && idx <= monitors.Length)
                return monitors[idx]
            return this._PrimaryFallback(monitors)
        }

        s := StrLower(Trim(String(spec)))
        if (s = "" || s = "primary")
            return this._PrimaryFallback(monitors)

        if (s = "left") {
            best := monitors[1]
            for m in monitors {
                if (m.work.left < best.work.left)
                    best := m
            }
            return best
        }

        if (s = "right") {
            best := monitors[1]
            for m in monitors {
                if (m.work.left > best.work.left)
                    best := m
            }
            return best
        }

        ; Match by monitor name if present
        for m in monitors {
            if (m.HasOwnProp("name") && InStr(StrLower(m.name), s))
                return m
        }

        return this._PrimaryFallback(monitors)
    }

    static _PrimaryFallback(monitors) {
        for m in monitors {
            if (m.HasOwnProp("isPrimary") && m.isPrimary)
                return m
        }
        return monitors[1]
    }

    static _Get(obj, key, defaultVal := "") {
        if (obj is Map)
            return obj.Has(key) ? obj[key] : defaultVal
        if IsObject(obj) && obj.HasOwnProp(key)
            return obj.%key%
        return defaultVal
    }
}
