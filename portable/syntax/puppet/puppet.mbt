///|
/// Placeholder until the native puppet mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("puppet", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
