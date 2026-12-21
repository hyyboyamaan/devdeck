# ClipForge Detection Layer

`Detector.Classify(text)` returns an `Array` of `{kind, confidence}` sorted by descending confidence (`0.0..1.0`).

## Confidence Rules

1. **Strict structural checks** (`0.95–0.99`):
   - `json`: validated with `Json.ParseStrict`.
   - `jwt`: 3 base64url segments whose header decodes to JSON containing `"alg"`.
   - `unix-timestamp`: 10- or 13-digit integer in the 2000–2100 range.
   - `uuid-list` / `email-list` / `jsonl` / `iso-date` / `url`.
2. **Heuristic & format checks** (`0.72–0.92`):
   - `markdown-table`, `stack-trace`, `xml`/`html`, `base64`/`base64url` (decoded bytes >= 85% printable), `csv`/`tsv`, `sql`, `hex`, `url-encoded`, `yaml`.
3. **Fallback** (`0.10–0.25`): `plain-lines`.
4. **Performance**: Heuristic checks inspect at most the first 16 KB (`MAX_SAMPLE_CHARS`).
