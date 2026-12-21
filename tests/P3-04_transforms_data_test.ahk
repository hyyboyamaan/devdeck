#Requires AutoHotkey v2.0

; ============================================================
; P3-04 JSON, YAML, CSV, Table, JSONL & JSONPath Tests
; ============================================================

#Include "..\modules\clipforge\transforms\DataFormats.ahk"

Test_P304_JsonYamlRoundTrip() {
    jsonIn := '{"a": 1, "b": ["x", "y"]}'
    yamlOut := DataTransforms.JsonToYaml(jsonIn)
    Assert.True(InStr(yamlOut, "a: 1") > 0, "JSON -> YAML emits map")
    backJson := DataTransforms.YamlToJson(yamlOut)
    parsed := Json_Parse(backJson)
    Assert.Equal(1, parsed["a"], "YAML -> JSON roundtrips number")
    Assert.Equal("y", parsed["b"][2], "YAML -> JSON roundtrips array")
}

Test_P304_CsvTableJsonlAndPath() {
    csvIn := 'name,note`n"Alice","hello, world"`n"Bob","say ""hi"""'
    jsonArr := DataTransforms.CsvToJson(csvIn)
    parsed := Json_Parse(jsonArr)
    Assert.Equal(2, parsed.Length, "CSV -> JSON parses 2 rows")
    Assert.Equal("hello, world", parsed[1]["note"], "RFC 4180 comma inside quotes")
    Assert.Equal('say "hi"', parsed[2]["note"], "RFC 4180 escaped quotes")

    csvBack := DataTransforms.JsonToCsv(jsonArr)
    Assert.True(InStr(csvBack, '"hello, world"') > 0, "JSON -> CSV re-quotes comma")

    md := "| col1 | col2 |`n| --- | --- |`n| v1 | v2 |"
    Assert.Equal("col1,col2`r`nv1,v2", DataTransforms.TableToCsv(md), "Markdown table -> CSV")

    Assert.Equal("v2", DataTransforms.JsonPath('{"a":{"b":[{"k":"v2"}]}}', "$.a.b[0].k"), "JSONPath query")

    jsonl := '{"x":1}`n{"x":2}'
    arrStr := DataTransforms.JsonlToJson(jsonl)
    Assert.Equal(2, Json_Parse(arrStr).Length, "JSONL -> JSON array")
    Assert.True(InStr(DataTransforms.JsonToJsonl(arrStr), "`r`n") > 0, "JSON array -> JSONL")
}

Test_P304_InvalidInputSafe() {
    TransformRegistry.Clear()
    DataTransforms.RegisterAll()
    tr := TransformRegistry.Get("json-pretty")
    res := TransformRegistry.SafeRun(tr, "{:}")
    Assert.True(res.error != "", "Invalid JSON yields error without crashing")
    TransformRegistry.Clear()
}

Test("P3-04 JSON <-> YAML roundtrip", Test_P304_JsonYamlRoundTrip)
Test("P3-04 CSV, Table, JSONL & JSONPath", Test_P304_CsvTableJsonlAndPath)
Test("P3-04 Invalid input safe", Test_P304_InvalidInputSafe)
