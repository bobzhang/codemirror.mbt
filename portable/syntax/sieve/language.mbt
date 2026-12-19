///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "sieve", aliases: ["siv"], build: _ => mode().tokenizer(), }]
}
