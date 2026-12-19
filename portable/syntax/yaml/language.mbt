///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "yaml", aliases: ["yml"], build: _ => mode().tokenizer(), }]
}
