///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "asciiarmor", aliases: ["pgp"], build: _ => mode().tokenizer(), }]
}
