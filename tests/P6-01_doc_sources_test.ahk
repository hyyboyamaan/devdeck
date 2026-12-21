#Requires AutoHotkey v2.0

; ============================================================
; P6-01 DOCPEEK SOURCES & OFFLINE CACHE TESTS
; ============================================================

Test_P6_01_OfflineCacheAndProjectDocs() {
    baseDir := A_Temp "\devdeck_p6_01_" A_TickCount
    projDir := baseDir "\proj"
    cacheDir := baseDir "\cache"
    DirCreate(projDir "\docs")
    DirCreate(cacheDir "\devdocs\python~3.12")

    ; Seed project docs
    FileAppend("# MyProj`nWelcome`n## Async Pipeline`nHow to run async jobs.`n", projDir "\README.md", "UTF-8")
    FileAppend("# Architecture`nDetails about queue.`n", projDir "\docs\arch.md", "UTF-8")

    ; Seed cached DevDocs index.json + db.json
    FileAppend('{"entries": [{"name": "asyncio.gather", "path": "library/asyncio-task#asyncio.gather", "type": "asyncio"}]}', cacheDir "\devdocs\python~3.12\index.json", "UTF-8")
    FileAppend('{"library/asyncio-task#asyncio.gather": "<p>Run awaitable objects concurrently.</p>"}', cacheDir "\devdocs\python~3.12\db.json", "UTF-8")

    ctx := Context()
    ctx.language := "python"
    ctx.projectRoot := projDir

    ; Offline search returns both project docs and cached DevDocs
    res := DocSources.Search("async", ctx, {offline: true, cacheDir: cacheDir})
    Assert.True(res.Length >= 2, "Offline search should return project docs and cached DevDocs")
    Assert.Equal("project-docs", res[1].source, "Project docs should rank highest")

    hasDevDocs := false
    for r in res {
        if (r.source = "devdocs" && InStr(r.title, "asyncio.gather"))
            hasDevDocs := true
    }
    Assert.True(hasDevDocs, "Cached DevDocs entry should be returned in offline mode")

    ; Missing cache + offline degrades quietly to []
    emptyRes := DocSources.Search("nonexistent_xyz", ctx, {offline: true, cacheDir: baseDir "\missing_cache"})
    Assert.Equal(0, emptyRes.Length)

    try DirDelete(baseDir, true)
}

Test("P6-01: DocSources project docs, offline DevDocs cache & quiet degradation", Test_P6_01_OfflineCacheAndProjectDocs)
