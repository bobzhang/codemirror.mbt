///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "jsx", aliases: [], build: _ => mode().tokenizer(), },
    { name: "tsx", aliases: [], build: _ => mode(typescript=true).tokenizer(), },
  ]
}
