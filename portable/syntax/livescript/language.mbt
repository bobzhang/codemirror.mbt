///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "livescript", aliases: ["ls"], build: _ => mode().tokenizer(), }]
}
