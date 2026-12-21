# Third-party libraries

Currently vendored:

- `lib/JSON.ahk` — JSON serialize/parse class.
  - Source: thqby / HotKeyIt (`ahk2_lib` JSON.ahk, modified from [HotKeyIt/Yaml](https://github.com/HotKeyIt/Yaml)); header version 1.0.8.
  - License: MIT.
  - Used via the `core/Json.ahk` facade (`Json_Parse` / `Json_Stringify`), which fixes the call convention: objects parse to `Map`, JSON booleans become `1`/`0` (`keepbooltype=false`).
  - Swap note: to replace this library, change the include in the entry point (`tests/run.ahk`) and reimplement the two facade functions; the rest of the app only calls the facade.
