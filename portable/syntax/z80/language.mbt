///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "z80", aliases: [], build: _ => mode().tokenizer(), },
    { name: "ez80", aliases: [], build: _ => mode(ez80=true).tokenizer(), },
  ]
}
