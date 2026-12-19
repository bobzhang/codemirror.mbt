///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("rpm", aliases=["rpm-spec", "spec"], build=_ => {
      mode().tokenizer()
    }),
    @syntax.Language::new("rpm-changes", build=_ => changes_mode().tokenizer()),
  ]
}
