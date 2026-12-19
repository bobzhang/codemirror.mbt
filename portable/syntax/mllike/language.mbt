///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "ocaml",
      aliases: ["mllike", "ml"],
      build: _ => mode().tokenizer(),
    },
    {
      name: "fsharp",
      aliases: ["f#"],
      build: _ => mode(dialect=FSharp).tokenizer(),
    },
    { name: "sml", aliases: [], build: _ => mode(dialect=SML).tokenizer(), },
  ]
}
