#Requires AutoHotkey v2.0

; ============================================================
; P4-04 CROSS-REPO STATUS TESTS
; ============================================================

Test_P4_04_CrossRepoStatus() {
    if !GitService.IsGitAvailable() {
        Log.Warn("Skipping P4-04 git fixture test because git is not installed")
        return
    }

    baseDir := A_Temp "\devdeck_p4_04_" A_TickCount
    DirCreate(baseDir)

    ; Create 20 fixture git repos inside baseDir (some dirty, most clean)
    i := 1
    while (i <= 20) {
        rName := Format("repo_{:02}", i)
        rDir := baseDir "\" rName
        DirCreate(rDir)
        GitService._RunGit(rDir, "init")
        GitService._RunGit(rDir, 'config user.email "test@example.com"')
        GitService._RunGit(rDir, 'config user.name "DevDeck Test"')
        FileAppend("hello " i "`n", rDir "\README.md", "UTF-8")
        GitService._RunGit(rDir, "add README.md")
        GitService._RunGit(rDir, 'commit -m "init"')

        if (i = 7 || i = 15) {
            FileAppend("dirty`n", rDir "\README.md", "UTF-8")
            if (i = 15)
                FileAppend("extra`n", rDir "\untracked.txt", "UTF-8")
        }
        i++
    }

    cfg := Map("scan_dirs", [baseDir], "max_concurrency", 4)
    repos := CrossRepoService.DiscoverRepos(cfg)
    Assert.Equal(20, repos.Length, "DiscoverRepos should find all 20 fixture repos")

    ; Synchronous scan + attention sorting
    entries := CrossRepoService.ScanAll(repos)
    Assert.Equal(20, entries.Length, "ScanAll should return 20 entries")
    Assert.Equal("repo_15", entries[1].name, "Most dirty repo (2 changes) should sort first")
    Assert.Equal("repo_07", entries[2].name, "Second dirty repo (1 change) should sort second")
    Assert.True(entries[3].dirty = 0, "Clean repos should sort after dirty repos")

    ; Async concurrency-limited scan + completion check
    doneFlag := false
    asyncCount := 0
    scanId := CrossRepoService.StartScan(repos, 4, "", (res, cancelled) => (asyncCount := res.Length, doneFlag := true))
    deadline := A_TickCount + 15000
    while (!doneFlag && A_TickCount < deadline) {
        Sleep(20)
    }
    Assert.True(doneFlag, "Async 20-repo scan should complete within timeout")
    Assert.Equal(20, asyncCount, "Async scan should return all 20 repos")

    ; Cancellation test
    cancelDone := false
    wasCancelled := false
    cancelId := CrossRepoService.StartScan(repos, 1, "", (res, cancelled) => (wasCancelled := cancelled, cancelDone := true))
    CrossRepoService.CancelScan(cancelId)
    deadline := A_TickCount + 5000
    while (!cancelDone && A_TickCount < deadline) {
        Sleep(10)
    }
    Assert.True(wasCancelled, "CancelScan should mark scan as cancelled")

    ; Module BuildItems smoke check
    mod := CrossRepoModule()
    mod.Init(cfg)
    items := mod.BuildItems(entries, repos)
    Assert.True(items.Length = 21, "BuildItems should include Fetch All + 20 repo items")

    try DirDelete(baseDir, true)
}

Test("P4-04: Cross-repo discovery, attention sorting, async scan & cancellation", Test_P4_04_CrossRepoStatus)
