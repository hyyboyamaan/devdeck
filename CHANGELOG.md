# Changelog

## [Unreleased]
- P0-01: Repo bootstrap.
- P0-02: Core utilities — `core/Log.ahk` (rotating file log), `core/Json.ahk`
  (facade over vendored `lib/JSON.ahk`), `core/Config.ahk` (defaults < global
  < project merge, JSONC-tolerant, never crashes on bad input). Test suite in
  `tests/P0-02_test.ahk`.
