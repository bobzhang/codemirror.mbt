///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("ocaml", aliases=["mllike", "ml"], build=_ => {
      mode().tokenizer()
    }),
    @syntax.Language::new("fsharp", aliases=["f#"], build=_ => {
      mode(dialect=FSharp).tokenizer()
    }),
    @syntax.Language::new("sml", build=_ => mode(dialect=SML).tokenizer()),
  ]
}
