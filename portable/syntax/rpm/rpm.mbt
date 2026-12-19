///|
/// Placeholder until the native rpm mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("rpm", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
pub fn changes_mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("rpm-changes", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let changes_tokenizer : @syntax.Tokenizer = changes_mode().tokenizer()
