///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "brainfuck", aliases: ["bf"], build: _ => mode().tokenizer(), }]
}
