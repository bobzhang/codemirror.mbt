///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "asterisk", aliases: [], build: _ => mode().tokenizer(), }]
}
