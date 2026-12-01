// The string stream's regexp methods, which use JavaScript regexps.

///|
/// Consume the next character if it matches the regexp.
pub fn StringStream::eat_re(self : StringStream, re : @js.RegExp) -> String? {
  let c = @js.str_char_at(self.string, self.pos)
  if c != "" && re.matches(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
pub fn StringStream::eat_while_re(self : StringStream, re : @js.RegExp) -> Bool {
  let start = self.pos
  while self.eat_re(re) is Some(_) {

  }
  self.pos > start
}

///|
/// Match a regexp at the current position. The regexp should normally be
/// anchored with `^`; matches that do not start at the current position
/// are rejected.
pub fn StringStream::match_re(
  self : StringStream,
  re : @js.RegExp,
  consume~ : Bool = true,
) -> @js.Match? {
  let rest = @js.str_slice(self.string, self.pos, self.string.length())
  match re.match_str(rest) {
    Some(m) =>
      if m.index > 0 {
        None
      } else {
        if consume {
          self.pos += m.text().length()
        }
        Some(m)
      }
    None => None
  }
}

///|
/// Like `match_re` but only reports whether it matched.
pub fn StringStream::matches(
  self : StringStream,
  re : @js.RegExp,
  consume~ : Bool = true,
) -> Bool {
  self.match_re(re, consume~) is Some(_)
}
