
#Requires AutoHotkey v2.0
#SingleInstance Force
#ErrorStdOut

; ============================================================
; TEST RUNNER
; ============================================================
; Responsibilities:
;   1. Load dependencies in deterministic order.
;   2. Register test files at compile time.
;   3. Parse and validate command-line arguments.
;   4. Detect test files that have not been wired.
;   5. Execute the test harness.
;   6. Return a meaningful process exit code.
;
; Exit codes:
;   0 = All tests passed.
;   1 = One or more tests failed.
;   2 = Invalid arguments or runner initialization failure.
;
; ============================================================


; ------------------------------------------------------------
; 1. DEPENDENCIES
; ------------------------------------------------------------

#Include "..\lib\JSON.ahk"
#Include "..\core\Json.ahk"
#Include "..\core\Log.ahk"
#Include "..\core\Config.ahk"

#Include "harness.ahk"


; ------------------------------------------------------------
; 2. TEST REGISTRATION
; ------------------------------------------------------------
; AHK #Include directives are compile-time declarations.
; Every test file must be explicitly included here.
;
; Keep the wiredTests map below synchronized with this list.

#Include "P0-02_test.ahk"
#Include "P0-04_exec_test.ahk"
#Include "P0-05_procinfo_test.ahk"
#Include "P0-06_fuzzy_test.ahk"
#Include "P0-07_overlay_test.ahk"
#Include "P0-08_registry_test.ahk"
#Include "P0-09_win_test.ahk"
#Include "P1-01_shell_test.ahk"
#Include "P1-02_context_test.ahk"
#Include "P1-03_context_editors_test.ahk"
#Include "P1-04_ports_collector_test.ahk"
#Include "P1-05_ports_module_test.ahk"
#Include "P2-01_parser_package_json_test.ahk"
#Include "P2-02_parsers_make_just_test.ahk"
#Include "P2-03_parsers_compose_procfile_test.ahk"
#Include "P2-04_parsers_py_tasks_test.ahk"
#Include "P2-05_runner_test.ahk"
#Include "P2-06_commanddeck_test.ahk"
#Include "P3-01_transform_registry_test.ahk"
#Include "P3-02_detector_test.ahk"
#Include "P3-03_transforms_enc_text_test.ahk"
#Include "P3-04_transforms_data_test.ahk"
#Include "P3-05_transforms_types_jwt_time_test.ahk"
#Include "P3-06_utility_belt_test.ahk"
#Include "P3-07_clipforge_test.ahk"
#Include "P4-01_git_test.ahk"
#Include "P4-02_ambient_widget_test.ahk"
#Include "P4-03_gitpulse_actions_test.ahk"
#Include "..\modules\workspace\Workspace.ahk"
#Include "P4-04_cross_repo_test.ahk"
#Include "P4-05_workspace_config_test.ahk"
#Include "..\modules\snippetforge\SnippetForge.ahk"
#Include "P4-06_workspace_launcher_test.ahk"
#Include "P4-07_workspace_session_test.ahk"
#Include "P5-01_snippet_parser_test.ahk"
#Include "P5-02_snippet_sources_test.ahk"
#Include "..\modules\logtail\LogTail.ahk"
#Include "P5-03_expander_test.ahk"
#Include "P5-04_snippetforge_test.ahk"
#Include "..\modules\docpeek\DocPeek.ahk"
#Include "P5-05_logtail_engine_test.ahk"
#Include "P5-06_logtail_ui_test.ahk"
#Include "P6-01_doc_sources_test.ahk"
#Include "..\core\SettingsUI.ahk"
#Include "..\core\Dist.ahk"
#Include "..\core\Resilience.ahk"
#Include "P6-02_webview2_test.ahk"
#Include "P6-03_docpeek_test.ahk"
#Include "P7-01_settings_ui_test.ahk"
#Include "P7-02_dist_test.ahk"
#Include "P7-03_resilience_test.ahk"


; ------------------------------------------------------------
; 3. CONFIGURATION
; ------------------------------------------------------------

EXIT_SUCCESS := 0
EXIT_FAILURE := 1
EXIT_ARGUMENT_ERROR := 2

; Expected test files.
; Map provides efficient expected O(1) membership lookup.

wiredTests := Map(
    "P0-02_test.ahk", true,
    "P0-04_exec_test.ahk", true,
    "P0-05_procinfo_test.ahk", true,
    "P0-06_fuzzy_test.ahk", true,
    "P0-07_overlay_test.ahk", true,
    "P0-08_registry_test.ahk", true,
    "P0-09_win_test.ahk", true,
    "P1-01_shell_test.ahk", true,
    "P1-02_context_test.ahk", true,
    "P1-03_context_editors_test.ahk", true,
    "P1-04_ports_collector_test.ahk", true,
    "P1-05_ports_module_test.ahk", true,
    "P2-01_parser_package_json_test.ahk", true,
    "P2-02_parsers_make_just_test.ahk", true,
    "P2-03_parsers_compose_procfile_test.ahk", true,
    "P2-04_parsers_py_tasks_test.ahk", true,
    "P2-05_runner_test.ahk", true,
    "P2-06_commanddeck_test.ahk", true,
    "P3-01_transform_registry_test.ahk", true,
    "P3-02_detector_test.ahk", true,
    "P3-03_transforms_enc_text_test.ahk", true,
    "P3-04_transforms_data_test.ahk", true,
    "P3-05_transforms_types_jwt_time_test.ahk", true,
    "P3-06_utility_belt_test.ahk", true,
    "P3-07_clipforge_test.ahk", true,
    "P4-01_git_test.ahk", true,
    "P4-02_ambient_widget_test.ahk", true,
    "P4-03_gitpulse_actions_test.ahk", true,
    "P4-04_cross_repo_test.ahk", true,
    "P4-05_workspace_config_test.ahk", true,
    "P4-06_workspace_launcher_test.ahk", true,
    "P4-07_workspace_session_test.ahk", true,
    "P5-01_snippet_parser_test.ahk", true,
    "P5-02_snippet_sources_test.ahk", true,
    "P5-03_expander_test.ahk", true,
    "P5-04_snippetforge_test.ahk", true,
    "P5-05_logtail_engine_test.ahk", true,
    "P5-06_logtail_ui_test.ahk", true,
    "P6-01_doc_sources_test.ahk", true,
    "P6-02_webview2_test.ahk", true,
    "P6-03_docpeek_test.ahk", true,
    "P7-01_settings_ui_test.ahk", true,
    "P7-02_dist_test.ahk", true,
    "P7-03_resilience_test.ahk", true
)


; ------------------------------------------------------------
; 4. COMMAND-LINE ARGUMENT PARSING
; ------------------------------------------------------------

ParseArguments(args) {
    options := {
        filter: ""
    }

    i := 1

    while (i <= args.Length) {
        arg := args[i]

        switch arg {
            case "--filter":
                if (i >= args.Length) {
                    throw Error("--filter requires a test-name substring.")
                }

                if (args[i + 1] = "") {
                    throw Error("--filter cannot have an empty value.")
                }

                options.filter := args[i + 1]
                i += 2
                continue

            default:
                throw Error("Unknown argument: " arg)
        }
    }

    return options
}


; ------------------------------------------------------------
; 5. TEST DISCOVERY
; ------------------------------------------------------------

DiscoverUnwiredTests(directory, registeredTests) {
    warnings := []

    try {
        Loop Files, directory "\*_test.ahk", "F" {
            fileName := A_LoopFileName

            if !registeredTests.Has(fileName) {
                warnings.Push(fileName)
            }
        }
    }
    catch as err {
        FileAppend(
            "WARN: Test-file discovery failed: "
            err.Message "`n",
            "*"
        )
    }

    return warnings
}


; ------------------------------------------------------------
; 6. MAIN EXECUTION
; ------------------------------------------------------------

Main() {
    global wiredTests
    global EXIT_SUCCESS
    global EXIT_FAILURE
    global EXIT_ARGUMENT_ERROR

    ; Parse command-line arguments.

    try {
        options := ParseArguments(A_Args)
    }
    catch as err {
        FileAppend(
            "ERROR: " err.Message "`n",
            "*"
        )

        FileAppend(
            "Usage: run.ahk [--filter <substring>]`n",
            "*"
        )

        return EXIT_ARGUMENT_ERROR
    }

    ; Apply harness configuration.

    Harness.filter := options.filter

    ; Discover test files that are not registered.

    unwiredTests := DiscoverUnwiredTests(
        A_ScriptDir,
        wiredTests
    )

    for fileName in unwiredTests {
        FileAppend(
            "WARN: Unwired test file: " fileName
            " (add its #Include directive and register it in wiredTests)`n",
            "*"
        )
    }

    ; Execute registered tests.

    try {
        failCount := Harness.RunAll()
    }
    catch as err {
        FileAppend(
            "FATAL: Test harness execution failed: "
            err.Message "`n",
            "*"
        )

        return EXIT_FAILURE
    }

    ; Determine process exit status.

    return failCount ? EXIT_FAILURE : EXIT_SUCCESS
}


; ------------------------------------------------------------
; 7. ENTRY POINT
; ------------------------------------------------------------

exitCode := Main()
ExitApp(exitCode)
