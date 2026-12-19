///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("haxe", aliases=["hx"], build=_ => mode().tokenizer()),
    @syntax.Language::new("hxml", build=_ => hxml_mode().tokenizer()),
  ]
}
