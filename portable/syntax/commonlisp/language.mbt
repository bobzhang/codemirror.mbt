///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("commonlisp", aliases=["common-lisp", "lisp", "cl"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
