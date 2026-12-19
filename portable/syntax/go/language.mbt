///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "go", aliases: ["golang"], build: _ => mode().tokenizer(), }]
}
