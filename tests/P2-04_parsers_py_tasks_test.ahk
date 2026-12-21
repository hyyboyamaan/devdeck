#Requires AutoHotkey v2.0

; ============================================================
; P2-04 pyproject.toml, tox.ini, and .vscode/tasks.json Tests
; ============================================================

#Include "..\modules\commanddeck\parsers\Pyproject.ahk"
#Include "..\modules\commanddeck\parsers\VsCodeTasks.ahk"

Test_P204_PyprojectAndTox() {
    toml := '
    (
    [project.scripts]
    cli = "app.cli:main"

    [tool.poetry.scripts]
    serve = "app.web:run"

    [tool.hatch.envs.default.scripts]
    cov = "pytest --cov"

    [tool.pdm.scripts]
    lint = "ruff check ."

    [tool.pytest.ini_options]
    testpaths = ["tests"]
    )'

    cmds := PyprojectParser.ParseTomlContent(toml, "C:\pyrepo", "uv run")
    Assert.Equal(5, cmds.Length, "Parses project, poetry, hatch, pdm, and pytest entries")
    Assert.Equal("uv run cli", cmds[1].command, "Uses uv run for project.scripts")
    Assert.Equal("poetry run serve", cmds[2].command, "Uses poetry run for poetry.scripts")
    Assert.Equal("hatch run cov", cmds[3].command, "Uses hatch run for hatch default env")
    Assert.Equal("pdm run lint", cmds[4].command, "Uses pdm run for pdm.scripts")
    Assert.Equal("uv run pytest", cmds[5].command, "Adds pytest entry")

    tox := "[tox]`nenvlist = py311, py312`n"
    tcmds := PyprojectParser.ParseToxContent(tox, "C:\pyrepo")
    Assert.Equal(2, tcmds.Length, "Parses tox envlist")
    Assert.Equal("tox -e py311", tcmds[1].command, "Formats tox command")
}

Test_P204_VsCodeTasksJsonc() {
    jsonc := '
    (
    {
      // JSONC comment
      "version": "2.0.0",
      "tasks": [
        {
          "label": "Build App",
          "command": "npm",
          "args": ["run", "build"],
          "options": { "cwd": "${workspaceFolder}\\web" },
        }
      ]
    }
    )'

    cmds := VsCodeTasksParser.ParseContent(jsonc, "C:\myrepo")
    Assert.Equal(1, cmds.Length, "Parses JSONC tasks.json")
    Assert.Equal("Build App", cmds[1].name, "Task label preserved")
    Assert.Equal("npm run build", cmds[1].command, "Command + args joined")
    Assert.Equal("C:\myrepo\web", cmds[1].cwd, "Substitutes ${workspaceFolder}")
}

Test("P2-04 pyproject.toml and tox.ini", Test_P204_PyprojectAndTox)
Test("P2-04 .vscode/tasks.json JSONC", Test_P204_VsCodeTasksJsonc)
