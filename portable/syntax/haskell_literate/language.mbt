///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "haskell-literate",
      aliases: ["lhs"],
      build: _ => mode().tokenizer(),
    },
  ]
}
