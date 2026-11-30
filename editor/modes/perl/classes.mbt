///|
fn word(c : UInt16) -> Bool {
  @lexer.ascii_word(c)
}

///|
fn upper(c : UInt16) -> Bool {
  c is ('A'..<='Z')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn sigil(c : UInt16) -> Bool {
  c is ('$' | '@' | '%')
}

///|
fn sigil_amp(c : UInt16) -> Bool {
  sigil(c) || c == '&'
}

///|
fn ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn upper_word(c : UInt16) -> Bool {
  upper(c) || c == '_'
}

///|
fn digit_lower(c : UInt16) -> Bool {
  digit(c) || c is ('a'..<='z')
}

///|
fn var_word(c : UInt16) -> Bool {
  word(c) || c == '$'
}

///|
fn after_term(c : UInt16) -> Bool {
  word(c) || c is ('/' | '>' | ']' | '}' | ')')
}

///|
fn delim(c : UInt16) -> Bool {
  c is ('^' | '\'' | '"' | '!' | '~' | '/')
}

///|
fn q_delim(c : UInt16) -> Bool {
  c is ('^' | '\'' | '"' | '!' | '~' | '/' | '(' | '[' | '{' | '<')
}

///|
fn special_var(c : UInt16) -> Bool {
  c
  is ('='
  | '|'
  | '\\'
  | '-'
  | '#'
  | '?'
  | '@'
  | ';'
  | ':'
  | '&'
  | '`'
  | '~'
  | '^'
  | '!'
  | '['
  | ']'
  | '*'
  | '\''
  | '"'
  | '$'
  | '+'
  | '.'
  | ','
  | '/'
  | '<'
  | '>'
  | '('
  | ')')
}

///|
fn op_char(c : UInt16) -> Bool {
  c
  is (':'
  | '+'
  | '-'
  | '^'
  | '*'
  | '$'
  | '&'
  | '%'
  | '@'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | '|'
  | '/'
  | '~'
  | '.')
}

///|
fn rx_modifier(c : UInt16) -> Bool {
  c
  is ('g'
  | 'o'
  | 's'
  | 'e'
  | 'x'
  | 'i'
  | 'm'
  | 'a'
  | 'c'
  | 'p'
  | 'l'
  | 'u'
  | 'd')
}
