#Requires AutoHotkey v2.0

; ============================================================
; P4-01 Git Service Layer Tests
; ============================================================

#Include "..\modules\gitpulse\Git.ahk"

Test_P401_PorcelainAndPrUrl() {
    sample := "# branch.oid abc123`n# branch.head main`n# branch.upstream origin/main`n# branch.ab +2 -1`n1 .M N... 100644 100644 100644 a b src/app.ahk`n1 M. N... 100644 100644 100644 a b README.md`n? untracked.txt`n"
    st := GitService.ParsePorcelainV2(sample)
    Assert.Equal("main", st.branch, "Parses branch.head")
    Assert.Equal("origin/main", st.upstream, "Parses branch.upstream")
    Assert.Equal(2, st.ahead, "Parses ahead count")
    Assert.Equal(1, st.behind, "Parses behind count")
    Assert.Equal(1, st.staged, "Counts staged files")
    Assert.Equal(1, st.unstaged, "Counts unstaged files")
    Assert.Equal(1, st.untracked, "Counts untracked files")

    Assert.Equal("https://github.com/org/repo/compare/main...feat/x?expand=1", GitService.BuildPrUrl("git@github.com:org/repo.git", "feat/x"), "Builds GitHub PR URL")
    Assert.Equal("https://gitlab.com/org/repo/-/merge_requests/new?merge_request[source_branch]=feat/x", GitService.BuildPrUrl("https://gitlab.com/org/repo.git", "feat/x"), "Builds GitLab MR URL")
}

Test_P401_LiveTempRepo() {
    if !GitService.IsGitAvailable()
        return ; skip if git not installed

    base := A_Temp "\DevDeckGitTest_" ProcessExist()
    DirCreate(base)
    try {
        Exec.Capture('git -C "' base '" init -b main')
        Exec.Capture('git -C "' base '" -c user.name="Dev" -c user.email="dev@example.com" commit --allow-empty -m "init"')
        FileAppend("hello`n", base "\a.txt", "UTF-8")

        root := GitService.RepoRoot(base)
        Assert.True(root != "", "RepoRoot resolves temp git repo")

        st := GitService.Status(base, false)
        Assert.Equal("main", st.branch, "Live repo branch is main")
        Assert.Equal(1, st.untracked, "Live repo detects 1 untracked file")

        logs := GitService.LogSummary(base, 5)
        Assert.Equal(1, logs.Length, "LogSummary returns initial commit")
        Assert.Equal("init", logs[1].subject, "LogSummary subject matches")
    } finally {
        try DirDelete(base, true)
    }
}

Test("P4-01 GitService porcelain v2 & PR URLs", Test_P401_PorcelainAndPrUrl)
Test("P4-01 GitService live temp repo", Test_P401_LiveTempRepo)
