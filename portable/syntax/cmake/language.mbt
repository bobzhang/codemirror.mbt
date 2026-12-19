///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "cmake", aliases: [], build: _ => mode().tokenizer(), }]
}
