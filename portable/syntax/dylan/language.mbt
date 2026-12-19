///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "dylan", aliases: ["dyl"], build: _ => mode().tokenizer(), }]
}
