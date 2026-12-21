#Requires AutoHotkey v2.0

; ============================================================
; DEVDECK DOCKER-COMPOSE PARSER (Restricted YAML Subset)
; ============================================================
; Limits: indentation-based parser for top-level `services:`
; keys and immediate `image`/`build`/`ports`/`command`/`profiles`
; string fields. YAML anchors/aliases degrade gracefully (service
; is still listed even if nested details are unparseable).
; ============================================================

class DockerComposeParser extends Parser {
    static _COMPOSE_FILES := ["docker-compose.yml", "docker-compose.yaml", "compose.yml", "compose.yaml"]

    Detect(root) {
        if (root = "")
            return false
        for f in DockerComposeParser._COMPOSE_FILES {
            if FileExist(root "\" f)
                return true
        }
        return false
    }

    Parse(root) {
        path := ""
        for f in DockerComposeParser._COMPOSE_FILES {
            if FileExist(root "\" f) {
                path := root "\" f
                break
            }
        }
        if (path = "")
            return []
        try {
            content := FileRead(path, "UTF-8")
        } catch {
            return []
        }
        return DockerComposeParser.ParseContent(content, root)
    }

    static ParseContent(content, root) {
        services := DockerComposeParser.ParseServices(content)
        cmds := []
        if (services.Length = 0)
            return cmds

        cmds.Push(Command({source: "docker-compose", name: "compose up -d", command: "docker compose up -d", cwd: root, description: "Start all services detached"}))
        cmds.Push(Command({source: "docker-compose", name: "compose down", command: "docker compose down", cwd: root, description: "Stop and remove containers"}))

        for svc in services {
            desc := svc.image != "" ? svc.image : (svc.build != "" ? "build: " svc.build : "service")
            cmds.Push(Command({source: "docker-compose", name: "up " svc.name, command: "docker compose up " svc.name, cwd: root, description: desc}))
            cmds.Push(Command({source: "docker-compose", name: "up -d " svc.name, command: "docker compose up -d " svc.name, cwd: root, description: desc}))
            cmds.Push(Command({source: "docker-compose", name: "logs -f " svc.name, command: "docker compose logs -f " svc.name, cwd: root, description: "Follow logs for " svc.name}))
            cmds.Push(Command({source: "docker-compose", name: "build " svc.name, command: "docker compose build " svc.name, cwd: root, description: "Build " svc.name}))
            cmds.Push(Command({source: "docker-compose", name: "exec " svc.name " sh", command: "docker compose exec " svc.name " sh", cwd: root, description: "Shell into " svc.name}))
        }
        return cmds
    }

    static ParseServices(content) {
        services := []
        normalized := StrReplace(content, "`r`n", "`n")
        inServices := false
        svcIndent := -1
        curSvc := ""

        for _, rawLine in StrSplit(normalized, "`n") {
            ; Strip comments outside quotes (best-effort)
            line := RegExReplace(rawLine, "\s+#.*$", "")
            trimmed := Trim(line)
            if (trimmed = "" || SubStr(trimmed, 1, 1) = "#")
                continue

            indent := StrLen(line) - StrLen(LTrim(line, " `t"))

            if (indent = 0) {
                if RegExMatch(trimmed, "^services\s*:") {
                    inServices := true
                    svcIndent := -1
                    curSvc := ""
                } else {
                    inServices := false
                    curSvc := ""
                }
                continue
            }

            if (!inServices)
                continue

            if (svcIndent = -1)
                svcIndent := indent

            if (indent = svcIndent && RegExMatch(trimmed, "^([A-Za-z0-9_.-]+)\s*:", &sm)) {
                curSvc := {name: sm[1], image: "", build: "", command: "", ports: "", profiles: ""}
                services.Push(curSvc)
            } else if (indent > svcIndent && IsObject(curSvc)) {
                if RegExMatch(trimmed, "^(image|build|command)\s*:\s*(.+)$", &fm) {
                    key := fm[1]
                    val := Trim(fm[2], ' "`'')
                    ; Ignore unresolved YAML aliases/anchors gracefully
                    if (SubStr(val, 1, 1) != "*" && SubStr(val, 1, 1) != "&")
                        curSvc.%key% := val
                }
            }
        }
        return services
    }
}
