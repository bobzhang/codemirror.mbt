///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "mirc", aliases: ["mrc"], build: _ => mode().tokenizer(), }]
}
