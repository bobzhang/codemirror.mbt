///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "diff", aliases: ["patch"], build: _ => mode().tokenizer(), }]
}
