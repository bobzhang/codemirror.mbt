///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "scheme", aliases: ["scm"], build: _ => mode().tokenizer(), }]
}
