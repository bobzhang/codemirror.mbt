///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "haxe", aliases: ["hx"], build: _ => mode().tokenizer(), },
    { name: "hxml", aliases: [], build: _ => hxml_mode().tokenizer(), },
  ]
}
