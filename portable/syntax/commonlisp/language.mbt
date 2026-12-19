///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "commonlisp",
      aliases: ["common-lisp", "lisp", "cl"],
      build: _ => mode().tokenizer(),
    },
  ]
}
