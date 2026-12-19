///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "mbox", aliases: [], build: _ => mode().tokenizer(), }]
}
