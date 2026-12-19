///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "toml", aliases: [], build: _ => mode().tokenizer(), }]
}
