///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "perl", aliases: ["pl", "pm"], build: _ => mode().tokenizer(), }]
}
