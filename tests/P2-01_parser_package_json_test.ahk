#Requires AutoHotkey v2.0

; ============================================================
; P2-01 Parser Framework + package.json Tests
; ============================================================

#Include "..\modules\commanddeck\parsers\Parser.ahk"
#Include "..\modules\commanddeck\parsers\PackageJson.ahk"

Test_P201_PackageManagerDetection() {
    base := A_Temp "\DevDeckPkgMgr_" ProcessExist()
    DirCreate(base)
    try {
        Assert.Equal("npm", PackageJsonParser.DetectManager(base), "Defaults to npm")

        FileAppend("", base "\pnpm-lock.yaml", "UTF-8")
        Assert.Equal("pnpm", PackageJsonParser.DetectManager(base), "Detects pnpm-lock.yaml")
        FileDelete(base "\pnpm-lock.yaml")

        FileAppend("", base "\yarn.lock", "UTF-8")
        Assert.Equal("yarn", PackageJsonParser.DetectManager(base), "Detects yarn.lock")
        FileDelete(base "\yarn.lock")

        FileAppend("", base "\bun.lockb", "UTF-8")
        Assert.Equal("bun", PackageJsonParser.DetectManager(base), "Detects bun.lockb")
    } finally {
        try DirDelete(base, true)
    }
}

Test_P201_ScriptOrderAndWorkspaces() {
    base := A_Temp "\DevDeckMono_" ProcessExist()
    wsWeb := base "\packages\web"
    DirCreate(wsWeb)

    rootPkg := '{`n  "name": "mono",`n  "workspaces": ["packages/*"],`n  "scripts": {`n    "zeta": "echo z",`n    "alpha": "echo a",`n    "dev": "vite"`n  }`n}'
    webPkg := '{`n  "name": "@mono/web",`n  "scripts": {`n    "build": "tsc"`n  }`n}'

    FileAppend(rootPkg, base "\package.json", "UTF-8")
    FileAppend("", base "\pnpm-lock.yaml", "UTF-8")
    FileAppend(webPkg, wsWeb "\package.json", "UTF-8")

    try {
        p := PackageJsonParser()
        Assert.True(p.Detect(base), "Detect returns true")
        cmds := p.Parse(base)

        Assert.Equal(4, cmds.Length, "Parses root (3) + workspace (1) scripts")
        Assert.Equal("zeta", cmds[1].name, "Preserves first script in file order")
        Assert.Equal("alpha", cmds[2].name, "Preserves second script in file order")
        Assert.Equal("dev", cmds[3].name, "Preserves third script in file order")
        Assert.Equal("pnpm run dev", cmds[3].command, "Uses detected pnpm manager")
        Assert.Equal("package.json (@mono/web)", cmds[4].source, "Workspace listed as separate source")
        Assert.True(InStr(cmds[4].cwd, "\packages\web") > 0, "Workspace command uses workspace cwd")
    } finally {
        try DirDelete(base, true)
    }
}

Test("P2-01 PackageManager detection", Test_P201_PackageManagerDetection)
Test("P2-01 package.json order & workspaces", Test_P201_ScriptOrderAndWorkspaces)
