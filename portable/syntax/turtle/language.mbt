///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "turtle", aliases: ["ttl"], build: _ => mode().tokenizer(), }]
}
