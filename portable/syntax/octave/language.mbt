///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "octave", aliases: ["matlab"], build: _ => mode().tokenizer(), }]
}
