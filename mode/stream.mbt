// STRING STREAM: fed to the mode parsers, provides helper functions to make
// parsers more succinct.

///|
/// Gives a stream access to surrounding lines and to the tokens of the base
/// mode (when running an overlay).
pub(open) trait LineOracle {
  /// The text of the line `n` lines after the current one, if any.
  fn look_ahead(Self, Int32) -> String?
  /// The base mode's token type and remaining size at a position.
  fn base_token(Self, Int32) -> (String?, Int32)?
}

///|
pub(all) struct StringStream {
  mut pos : Int32
  mut start : Int32
  mut string : String
  tab_size : Int32
  mut last_column_pos : Int32
  mut last_column_value : Int32
  mut line_start : Int32
  line_oracle : &LineOracle?
}

///|
pub fn StringStream::new(
  string : String,
  tab_size~ : Int32 = 8,
  oracle? : &LineOracle,
) -> StringStream {
  {
    pos: 0,
    start: 0,
    string,
    tab_size: if tab_size == 0 {
      8
    } else {
      tab_size
    },
    last_column_pos: 0,
    last_column_value: 0,
    line_start: 0,
    line_oracle: oracle,
  }
}

///|
pub fn StringStream::eol(self : StringStream) -> Bool {
  self.pos >= self.string.length()
}

///|
pub fn StringStream::sol(self : StringStream) -> Bool {
  self.pos == self.line_start
}

///|
/// The next character, without consuming it.
pub fn StringStream::peek(self : StringStream) -> String? {
  if self.pos < self.string.length() {
    Some(@js.str_char_at(self.string, self.pos))
  } else {
    None
  }
}

///|
/// The next character as a string, or "" at the end of the line.
pub fn StringStream::peek_str(self : StringStream) -> String {
  @js.str_char_at(self.string, self.pos)
}

///|
pub fn StringStream::next(self : StringStream) -> String? {
  if self.pos < self.string.length() {
    let c = @js.str_char_at(self.string, self.pos)
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
/// Consume the next character if it equals `ch`.
pub fn StringStream::eat(self : StringStream, ch : String) -> String? {
  let c = @js.str_char_at(self.string, self.pos)
  if c != "" && c == ch {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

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
/// Consume the next character if the predicate accepts it.
pub fn StringStream::eat_fn(
  self : StringStream,
  f : (String) -> Bool,
) -> String? {
  let c = @js.str_char_at(self.string, self.pos)
  if c != "" && f(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
/// Consume the next character if it is one of the characters in `chars`.
pub fn StringStream::eat_any(self : StringStream, chars : String) -> String? {
  let c = @js.str_char_at(self.string, self.pos)
  if c != "" && @js.str_index_of(chars, c, 0) >= 0 {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
pub fn StringStream::eat_while(self : StringStream, ch : String) -> Bool {
  let start = self.pos
  while self.eat(ch) is Some(_) {

  }
  self.pos > start
}

///|
pub fn StringStream::eat_while_re(self : StringStream, re : @js.RegExp) -> Bool {
  let start = self.pos
  while self.eat_re(re) is Some(_) {

  }
  self.pos > start
}

///|
pub fn StringStream::eat_while_fn(
  self : StringStream,
  f : (String) -> Bool,
) -> Bool {
  let start = self.pos
  while self.eat_fn(f) is Some(_) {

  }
  self.pos > start
}

///|
let space_re : @js.RegExp = @js.RegExp::new("[\\s\\u00a0]")

///|
pub fn StringStream::eat_space(self : StringStream) -> Bool {
  let start = self.pos
  while self.pos < self.string.length() &&
        space_re.matches(@js.str_char_at(self.string, self.pos)) {
    self.pos += 1
  }
  self.pos > start
}

///|
pub fn StringStream::skip_to_end(self : StringStream) -> Unit {
  self.pos = self.string.length()
}

///|
/// Skip to the next occurrence of `ch` on the line. Returns false (and does
/// not move) if it is not found.
pub fn StringStream::skip_to(self : StringStream, ch : String) -> Bool {
  let found = @js.str_index_of(self.string, ch, self.pos)
  if found > -1 {
    self.pos = found
    true
  } else {
    false
  }
}

///|
pub fn StringStream::back_up(self : StringStream, n : Int32) -> Unit {
  self.pos -= n
}

///|
pub fn StringStream::column(self : StringStream) -> Int32 {
  if self.last_column_pos < self.start {
    self.last_column_value = count_column(
      self.string,
      end=self.start,
      self.tab_size,
      start_index=self.last_column_pos,
      start_value=self.last_column_value,
    )
    self.last_column_pos = self.start
  }
  self.last_column_value -
  (if self.line_start != 0 {
    count_column(self.string, end=self.line_start, self.tab_size)
  } else {
    0
  })
}

///|
pub fn StringStream::indentation(self : StringStream) -> Int32 {
  count_column(self.string, self.tab_size) -
  (if self.line_start != 0 {
    count_column(self.string, end=self.line_start, self.tab_size)
  } else {
    0
  })
}

///|
/// Match a literal string at the current position.
pub fn StringStream::match_str(
  self : StringStream,
  pattern : String,
  consume~ : Bool = true,
  case_insensitive~ : Bool = false,
) -> Bool {
  let substr = @js.str_slice(self.string, self.pos, self.pos + pattern.length())
  let eq = if case_insensitive {
    @js.to_lower(substr) == @js.to_lower(pattern)
  } else {
    substr == pattern
  }
  if eq {
    if consume {
      self.pos += pattern.length()
    }
    true
  } else {
    false
  }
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

///|
pub fn StringStream::current(self : StringStream) -> String {
  @js.str_slice(self.string, self.start, self.pos)
}

///|
pub fn[T] StringStream::hide_first_chars(
  self : StringStream,
  n : Int32,
  inner : () -> T,
) -> T {
  self.line_start += n
  let r = inner()
  self.line_start -= n
  r
}

///|
/// The text of the line `n` lines below the current one.
pub fn StringStream::look_ahead(self : StringStream, n : Int32) -> String? {
  match self.line_oracle {
    Some(o) => o.look_ahead(n)
    None => None
  }
}

///|
/// When running in an overlay, the base mode's token at this position.
pub fn StringStream::base_token(self : StringStream) -> (String?, Int32)? {
  match self.line_oracle {
    Some(o) => o.base_token(self.pos)
    None => None
  }
}
