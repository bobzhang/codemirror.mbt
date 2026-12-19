///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "nsis", aliases: ["nsi", "nsh"], build: _ => mode().tokenizer(), }]
}
