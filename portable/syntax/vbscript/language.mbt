///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "vbscript", aliases: ["vbs"], build: _ => mode().tokenizer(), }]
}
