///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "stylus", aliases: ["styl"], build: _ => mode().tokenizer(), }]
}
