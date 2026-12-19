///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "cypher", aliases: ["cyp"], build: _ => mode().tokenizer(), }]
}
