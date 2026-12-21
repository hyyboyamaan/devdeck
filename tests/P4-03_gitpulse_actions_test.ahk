#Requires AutoHotkey v2.0

; ============================================================
; P4-03 GitPulse Quick Panel Actions Tests
; ============================================================

#Include "..\modules\gitpulse\GitPulse.ahk"

Test_P403_DestructiveConfirmation() {
    Assert.True(GitPulseModule.IsDestructiveOp("hard-reset"), "hard-reset is destructive")
    Assert.True(GitPulseModule.IsDestructiveOp("force-push"), "force-push is destructive")
    Assert.Equal(false, GitPulseModule.VerifyDestructiveConfirmation("hard-reset", "CONFIRM", false), "Blocked when disabled in config")
    Assert.Equal(false, GitPulseModule.VerifyDestructiveConfirmation("hard-reset", "yes", true), "Blocked without exact CONFIRM")
    Assert.True(GitPulseModule.VerifyDestructiveConfirmation("hard-reset", "CONFIRM", true), "Allowed with config + CONFIRM")
}

Test_P403_BranchCommitStashOnTempRepo() {
    if !GitService.IsGitAvailable()
        return

    base := A_Temp "\DevDeckGitPulse_" ProcessExist()
    DirCreate(base)
    try {
        Exec.Capture('git -C "' base '" init -b main')
        Exec.Capture('git -C "' base '" config user.name "Dev"')
        Exec.Capture('git -C "' base '" config user.email "dev@example.com"')
        FileAppend("v1`n", base "\file.txt", "UTF-8")
        GitPulseModule.CommitChanges(base, "initial", true)

        GitPulseModule.CreateBranch(base, "feat/test")
        st := GitService.Status(base, false)
        Assert.Equal("feat/test", st.branch, "CreateBranch switches to feat/test")

        FileAppend("v2`n", base "\file.txt", "UTF-8")
        GitPulseModule.StashPush(base, "wip")
        stClean := GitService.Status(base, false)
        Assert.Equal(0, stClean.unstaged, "StashPush cleans working tree")

        GitPulseModule.StashPop(base)
        stDirty := GitService.Status(base, false)
        Assert.Equal(1, stDirty.unstaged, "StashPop restores change")
    } finally {
        try DirDelete(base, true)
    }
}

Test("P4-03 GitPulse destructive confirmation", Test_P403_DestructiveConfirmation)
Test("P4-03 GitPulse branch/commit/stash on temp repo", Test_P403_BranchCommitStashOnTempRepo)
