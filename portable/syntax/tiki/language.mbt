///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "tiki", aliases: ["tikiwiki"], build: _ => mode().tokenizer(), }]
}
