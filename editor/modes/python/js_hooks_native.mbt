///|
fn pattern(_spec : @mode.ModeSpec, _key : String) -> @shared.Matcher? {
  None
}

///|
fn parse_version(s : String) -> Double {
  parse_version_portable(s)
}

///|
fn word_pattern(words : Array[String]) -> @shared.Matcher {
  word_pattern_portable(words)
}
