///|
type UnitRule = (String, Int32) -> Bool

///|
type Matcher = (String, Int32) -> Int32?

///|
fn one_of(units : String) -> UnitRule {
  (line, i) => line.get(i) is Some(c) && units.contains_code_unit(c)
}

///|
fn word_unit(line : String, i : Int32) -> Bool {
  line.get(i) is Some(c) && @lexer.ascii_word(c)
}

///|
let default_punctuation : UnitRule = one_of("[]{}(),;:.")

///|
let default_operator : UnitRule = one_of("+-*&%=<>!?|/")

///|
fn default_number_start(line : String, i : Int32) -> Bool {
  line.get(i) is Some('0'..<='9' | '.')
}

///|
fn default_identifier(line : String, i : Int32) -> Bool {
  line.get(i) is Some(c) && (c >= 0xa1 || c == '$' || @lexer.ascii_word(c))
}

///|
let identifier_char : UnitRule = default_identifier

///|
fn meta_word_char(line : String, i : Int32) -> Bool {
  word_unit(line, i) || line.get(i) == Some('$')
}

///|
let php_identifier_char : UnitRule = meta_word_char

///|
fn cpp14_literal_char(line : String, i : Int32) -> Bool {
  word_unit(line, i) || line.get(i) is Some('.' | '\'')
}

///|
fn heredoc_word_char(line : String, i : Int32) -> Bool {
  word_unit(line, i) || line.get(i) == Some('.')
}

///|
let quote_char : UnitRule = one_of("'\"")

///|
let dart_identifier_char : UnitRule = word_unit

///|
fn dart_meta_char(line : String, i : Int32) -> Bool {
  meta_word_char(line, i) || line.get(i) == Some('.')
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
fn starts(line : String, pos : Int32, text : String) -> Bool {
  pos >= 0 &&
  pos <= line.length() &&
  text.length() <= line.length() - pos &&
  line.unsafe_range_equal(start=pos, text, other_start=0, len=text.length())
}

///|
fn type_prefix(line : String, end : Int32) -> Bool {
  if end > 0 && line[end - 1] == '*' {
    return true
  }
  let mut i = end
  while i > 0 && @tokenizer.is_space(line[i - 1]) {
    i -= 1
  }
  if i < 2 {
    return false
  }
  match line[i - 1] {
    '*' | ']' => !@tokenizer.is_space(line[i - 2])
    '>' =>
      i >= 3 &&
      !(line[i - 2] is ('-' | ' ')) &&
      !@tokenizer.is_space(line[i - 3])
    _ => false
  }
}

///|
fn case_or_default(text : String) -> Bool {
  for w in ["case", "default"] {
    if text.has_prefix(w) && !word_unit(text, w.length()) {
      return true
    }
  }
  false
}

///|
fn annotation_indent(text : String) -> Bool {
  text.get(0) == Some('@') &&
  @lexer.take_while(text, 1, c => !line_break(c)) == text.length()
}

///|
fn last_nonbreak_unit(line : String, pos : Int32) -> Int32? {
  if pos + 1 == line.length() && !line_break(line[pos]) {
    Some(1)
  } else {
    None
  }
}

///|
fn comment_start(line : String, pos : Int32) -> Int32? {
  if line.get(pos) == Some('/') && line.get(pos + 1) is Some('/' | '*') {
    Some(2)
  } else {
    None
  }
}

///|
fn opening_paren_after_space(line : String, pos : Int32) -> Int32? {
  let i = @tokenizer.whitespace_end(line, pos)
  if line.get(i) == Some('(') {
    Some(i + 1 - pos)
  } else {
    None
  }
}

///|
fn line_end_or_comment(line : String, pos : Int32) -> Int32? {
  let i = @tokenizer.whitespace_end(line, pos)
  if i == line.length() ||
    (
      starts(line, i, "//") &&
      @lexer.take_while(line, i + 2, c => !line_break(c)) == line.length()
    ) {
    Some(line.length() - pos)
  } else {
    None
  }
}

///|
fn raw_prefix(line : String, pos : Int32) -> Int32? {
  for prefix in ["R", "u8R", "uR", "UR", "LR"] {
    if starts(line, pos, prefix) {
      return Some(prefix.length())
    }
  }
  None
}

///|
fn unicode_prefix(line : String, pos : Int32) -> Int32? {
  if starts(line, pos, "u8") {
    Some(2)
  } else if line.get(pos) is Some('u' | 'U' | 'L') {
    Some(1)
  } else {
    None
  }
}

///|
fn quote_prefix(line : String, pos : Int32) -> Int32? {
  if quote_char(line, pos) {
    Some(1)
  } else {
    None
  }
}

///|
fn triple_quote_end(line : String, pos : Int32) -> Int32? {
  if pos + 2 == line.length() && starts(line, pos, "\"\"") {
    Some(2)
  } else {
    None
  }
}

///|
fn scala_char(line : String, pos : Int32) -> Int32? {
  match line.get(pos) {
    None | Some('\'') => None
    Some('\\') => {
      let end = @lexer.take_while(line, pos + 1, c => {
        c != '\'' && !@tokenizer.is_space(c)
      })
      if end > pos + 1 && line.get(end) == Some('\'') {
        Some(end + 1 - pos)
      } else {
        None
      }
    }
    Some(_) => if line.get(pos + 1) == Some('\'') { Some(2) } else { None }
  }
}

///|
fn has_lowercase(word : String, index : Int32) -> Bool {
  guard word.get(index) is Some(c) &&
    !c.is_leading_surrogate() &&
    !c.is_trailing_surrogate() else {
    return false
  }
  if c < 0x80 {
    return c is ('A'..<='Z')
  }
  let letter = word[index:index + 1]
  @case_mapping.lowercase(letter) != letter.to_owned()
}

///|
fn has_uppercase(word : String, index : Int32) -> Bool {
  guard word.get(index) is Some(c) &&
    !c.is_leading_surrogate() &&
    !c.is_trailing_surrogate() else {
    return false
  }
  if c < 0x80 {
    return c is ('a'..<='z')
  }
  let letter = word[index:index + 1]
  @case_mapping.uppercase(letter) != letter.to_owned()
}

///|
fn dart_upper(word : String) -> Bool {
  let i = @lexer.take_while(word, 0, c => c is ('_' | '$'))
  word.get(i) is Some('A'..<='Z') &&
  @lexer.take_while(word, i + 1, c => c == '$' || @lexer.ascii_word(c)) ==
  word.length()
}

///|
fn php_variable(line : String, pos : Int32) -> Int32? {
  if line.get(pos) == Some('$') &&
    line.get(pos + 1) is Some('a'..<='z' | 'A'..<='Z' | '_') {
    Some(@lexer.take_while(line, pos + 2, @lexer.ascii_word) - pos)
  } else {
    None
  }
}

///|
fn php_object_access(line : String, pos : Int32) -> Int32? {
  if starts(line, pos, "->") && word_unit(line, pos + 2) {
    Some(3)
  } else {
    None
  }
}

///|
fn php_interpolation(line : String, pos : Int32) -> Int32? {
  if starts(line, pos, "${") {
    Some(2)
  } else {
    php_variable(line, pos)
  }
}

///|
fn token_run(line : String, pos : Int32, accepts : (UInt16) -> Bool) -> Int32? {
  let end = @lexer.take_while(line, pos, accepts)
  if end == pos {
    None
  } else {
    Some(end - pos)
  }
}

///|
fn php_index_number(line : String, pos : Int32) -> Int32? {
  if line.get(pos) is Some('0'..<='9') {
    token_run(line, pos, c => c == '.' || @lexer.ascii_word(c))
  } else {
    None
  }
}

///|
fn php_index_word(line : String, pos : Int32) -> Int32? {
  token_run(line, pos, c => c == '$' || @lexer.ascii_word(c))
}

///|
fn php_member(line : String, pos : Int32) -> Int32? {
  token_run(line, pos, @lexer.ascii_word)
}

///|
fn heredoc_start(line : String, pos : Int32) -> Int32? {
  if starts(line, pos, "<<") {
    Some(@tokenizer.whitespace_end(line, pos + 2) - pos)
  } else {
    None
  }
}

///|
fn numeric_rule(match_number : (StringView) -> Int32?) -> Matcher {
  (line, pos) => {
    // All number prefixes are ASCII. A raw editor can start on either half
    // of a surrogate, where a scalar-aligned view would start elsewhere.
    guard line.get(pos) is Some(c) && c <= 0x7f else { return None }
    match_number(line[pos:])
  }
}

///|
let default_number : Matcher = numeric_rule(tail => {
  lexmatch tail with longest {
    (
      re"^(?:0[xX][a-fA-F0-9]+|0[bB][01]+|(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?)(?:[uU]|[lL][lL]?|[fF])?" as number,
      after=_,
    ) => Some(number.length())
    _ => None
  }
})

///|
let java_number : Matcher = numeric_rule(tail => {
  lexmatch tail with longest {
    (
      re"^(?:0[xX][a-fA-F0-9_]+|0[bB][01_]+|(?:[0-9_]+\.?[0-9]*|\.[0-9]+)(?:[eE][+\-]?[0-9_]+)?)(?:[uU]|[lL][lL]?|[fF])?" as number,
      after=_,
    ) => Some(number.length())
    _ => None
  }
})

///|
let kotlin_number : Matcher = numeric_rule(tail => {
  lexmatch tail with longest {
    (
      re"^(?:0[xX][a-fA-F0-9_]+|0[bB][01_]+|(?:[0-9_]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+\-]?[0-9_]+)?)(?:[uU][lL]?|[lL]|[fF])?" as number,
      after=_,
    ) => Some(number.length())
    _ => None
  }
})

///|
let dart_number : Matcher = numeric_rule(tail => {
  lexmatch tail with longest {
    (
      re"^(?:0[xX][a-fA-F0-9_]+|(?:[0-9_]+\.?[0-9_]*|\.[0-9_]+)(?:[eE][+\-]?[0-9_]+)?)" as number,
      after=_,
    ) => Some(number.length())
    _ => None
  }
})

///|
// The original final alternative was empty. A bare radix prefix is still
// styled as a number, but must consume its '#' or '$' so runMode can advance.
let ceylon_number : Matcher = numeric_rule(tail => {
  lexmatch tail with longest {
    (
      re"^(?:#[a-fA-F0-9_]+|\$[01_]+|[0-9_]+[kKmMgGtTpPuUnNfF]?|[#$])" as number,
      after=_,
    ) => Some(number.length())
    _ => None
  }
})
