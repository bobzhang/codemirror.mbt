///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new(
      "javascript",
      aliases=["js", "mjs", "cjs", "ecmascript", "node"],
      build=_ => mode().tokenizer(),
    ),
    @syntax.Language::new("typescript", aliases=["ts", "mts", "cts"], build=_ => {
      mode(dialect=TypeScript).tokenizer()
    }),
    @syntax.Language::new("json", aliases=["jsonl", "ndjson"], build=_ => {
      json().tokenizer()
    }),
    @syntax.Language::new("jsonc", aliases=["json5"], build=_ => {
      mode(dialect=Json).tokenizer()
    }),
    @syntax.Language::new("jsonld", aliases=["json-ld"], build=_ => {
      mode(dialect=JsonLd).tokenizer()
    }),
  ]
}
