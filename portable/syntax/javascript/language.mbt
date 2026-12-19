///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "javascript",
      aliases: ["js", "mjs", "cjs", "ecmascript", "node"],
      build: _ => mode().tokenizer(),
    },
    {
      name: "typescript",
      aliases: ["ts", "mts", "cts"],
      build: _ => mode(dialect=TypeScript).tokenizer(),
    },
    { name: "json", aliases: [], build: _ => mode(dialect=Json).tokenizer(), },
    {
      name: "jsonld",
      aliases: ["json-ld"],
      build: _ => mode(dialect=JsonLd).tokenizer(),
    },
  ]
}
