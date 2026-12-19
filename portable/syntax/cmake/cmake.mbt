///|
/// Placeholder until the native cmake mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("cmake", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
