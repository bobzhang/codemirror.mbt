///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "cobol", aliases: ["cbl", "cob"], build: _ => mode().tokenizer(), }]
}
