///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "rust", aliases: ["rs"], build: _ => mode().tokenizer(), }]
}
