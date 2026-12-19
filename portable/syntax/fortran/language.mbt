///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("fortran", aliases=["f90", "f95"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
