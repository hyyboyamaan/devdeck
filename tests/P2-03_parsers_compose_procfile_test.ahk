#Requires AutoHotkey v2.0

; ============================================================
; P2-03 docker-compose and Procfile Parser Tests
; ============================================================

#Include "..\modules\commanddeck\parsers\DockerCompose.ahk"
#Include "..\modules\commanddeck\parsers\Procfile.ahk"

Test_P203_DockerComposeParser() {
    yml := '
    (
    x-common: &common
      restart: unless-stopped

    services:
      web:
        <<: *common
        image: nginx:alpine
        ports:
          - "8080:80"
      api:
        build: ./api
        command: *missing_alias
    )'

    svcs := DockerComposeParser.ParseServices(yml)
    Assert.Equal(2, svcs.Length, "Parses both services despite anchors/aliases")
    Assert.Equal("web", svcs[1].name, "First service is web")
    Assert.Equal("nginx:alpine", svcs[1].image, "Image parsed")
    Assert.Equal("api", svcs[2].name, "Second service is api")
    Assert.Equal("./api", svcs[2].build, "Build path parsed")

    cmds := DockerComposeParser.ParseContent(yml, "C:\repo")
    Assert.True(cmds.Length >= 12, "Generates compose up/down/logs/build/exec commands")
    Assert.Equal("docker compose up web", cmds[3].command, "Generates service up command")
}

Test_P203_ProcfileParser() {
    pf := '
    (
    # Comment
    web: bundle exec puma -C config/puma.rb
    worker: sidekiq -C config/sidekiq.yml
    )'

    cmds := ProcfileParser.ParseContent(pf, "C:\repo")
    Assert.Equal(2, cmds.Length, "Parses 2 Procfile entries")
    Assert.Equal("web", cmds[1].name, "First Procfile name")
    Assert.Equal("bundle exec puma -C config/puma.rb", cmds[1].command, "First Procfile command")
    Assert.Equal("worker", cmds[2].name, "Second Procfile name")
}

Test("P2-03 docker-compose parser with anchors", Test_P203_DockerComposeParser)
Test("P2-03 Procfile parser", Test_P203_ProcfileParser)
