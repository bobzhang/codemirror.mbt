///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "css", aliases: [], build: _ => mode().tokenizer(), },
    { name: "scss", aliases: [], build: _ => mode(dialect=Scss).tokenizer(), },
    { name: "less", aliases: [], build: _ => mode(dialect=Less).tokenizer(), },
  ]
}
