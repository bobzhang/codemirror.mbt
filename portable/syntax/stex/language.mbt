///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "stex",
      aliases: ["latex", "tex"],
      build: resolve => mode(resolve~).tokenizer(),
    },
  ]
}
