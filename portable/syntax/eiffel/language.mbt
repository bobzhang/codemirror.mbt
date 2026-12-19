///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "eiffel", aliases: ["e"], build: _ => mode().tokenizer(), }]
}
