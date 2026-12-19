///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "crystal", aliases: ["cr"], build: _ => mode().tokenizer(), }]
}
