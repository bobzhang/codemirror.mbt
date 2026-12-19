///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "dockerfile", aliases: ["docker"], build: _ => mode().tokenizer(), }]
}
