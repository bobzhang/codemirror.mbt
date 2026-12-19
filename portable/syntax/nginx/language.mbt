///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "nginx", aliases: [], build: _ => mode().tokenizer(), }]
}
