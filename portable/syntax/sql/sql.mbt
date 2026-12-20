///|
/// SQL as a `Mode[State]`, in one of CodeMirror's dialects.
///
/// The dialect is configuration: its word lists, which characters are
/// operators, which quotes delimit strings and identifiers, its comment
/// styles and number forms, and its variable sigils. Words are matched
/// case-insensitively. A word is a keyword, a built-in type, a client
/// command, or else a name: a function before `(`, a property after `.`,
/// and otherwise a variable.
///
/// Block comments (which nest) and strings span lines; the state is which
/// of them, if any, the line being started continues.
pub fn mode(dialect~ : Dialect = standard) -> @syntax.Mode[State] {
  let words : Map[String, @syntax.Tag] = Map([])
  // Earlier lists win, as in CodeMirror: atoms, built-ins, keywords,
  // client commands. Date words that are on no list are types.
  for
    list in [
      (dialect.atoms, keyword),
      (dialect.builtin, builtin_type),
      (dialect.keywords, keyword),
      (dialect.client, client),
      (dialect.dates, builtin_type),
    ] {
    let (text, tag) = list
    for word in split_words(text) {
      if !words.contains(word) {
        words[word] = tag
      }
    }
  }
  let config = Config::{ dialect, words, }
  @syntax.Mode::new(dialect.name, initial=Code, tokenize_line=(
    line,
    state,
    sink,
  ) => Line::{ text: line, sink, config, pos: 0, }.run(state))
  // Parentheses: subqueries, column lists and `CREATE TABLE` bodies.
  .with_folding([
    Brackets("()"),
    BlockComments("/*", "*/", nested=true),
    LineComments("--", docs=None),
    Regions(prefix="--", start="#region", end="#endregion"),
  ])
}

///|
/// One of CodeMirror's SQL dialects. Word lists are lower case and
/// separated by white space; character sets are strings of characters.
pub(all) struct Dialect {
  name : String
  keywords : String
  builtin : String
  /// Constants such as `true` and `null`, highlighted as keywords.
  atoms : String
  /// Commands of the dialect's command-line client.
  client : String
  /// Words that may begin a date literal, such as `DATE '2020-01-01'`.
  dates : String
  operator_chars : String
  brackets : String
  punctuation : String
  /// Backslashes escape characters in strings.
  backslash_escapes : Bool
  /// `"..."` is a string; otherwise it is an identifier or plain.
  double_quote_strings : Bool
  /// `N'...'` is a national character string.
  n_char_cast : Bool
  /// `_utf8'...'` names a character set.
  charset_cast : Bool
  /// `0b101` and `b'101'`.
  binary_numbers : Bool
  /// `0x1F` and `x'1F'`.
  hex_numbers : Bool
  /// `1.` is a number.
  decimalless_floats : Bool
  /// `.5` is a number.
  zeroless_floats : Bool
  /// `//` starts a comment.
  slash_comments : Bool
  /// `#` starts a comment.
  hash_comments : Bool
  /// `--` starts a comment only before a space or the line end.
  dash_comment_space : Bool
  /// `E'...'` is a string with backslash escapes.
  escape_constants : Bool
  /// Characters that start a variable or parameter, such as `@` or `:`.
  variable_sigils : String
  /// Characters that quote identifiers, such as `` ` `` or `"`.
  identifier_quotes : String
  /// `\g`, `\N` and the other backslash commands of the MySQL client.
  client_commands : Bool
  /// `[name]` is a quoted identifier.
  bracket_identifiers : Bool
}

///|
/// Every dialect, by the names the language registry uses.
pub let dialects : ReadOnlyArray[Dialect] = [
  standard, mysql, mariadb, sqlite, postgres, mssql, plsql, hive, cassandra, gql,
  greenplum, sparksql, esper, trino,
]

///|
/// What the line being started continues.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// A block comment, at this nesting depth.
  Comment(Int32)
  /// A string, by its quote, and whether backslashes escape in it.
  Quoted(UInt16, Bool)
}

///|
priv struct Config {
  dialect : Dialect
  /// Each listed word, lower case, and its tag.
  words : Map[String, @syntax.Tag]
}

///|
fn split_words(text : String) -> Array[String] {
  let out = []
  let mut start = -1
  for i in 0..<=text.length() {
    let space = i == text.length() || text[i] is (' ' | '\n' | '\t')
    if space && start >= 0 {
      out.push(text[start:i].to_owned())
      start = -1
    } else if !space && start < 0 {
      start = i
    }
  }
  out
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let builtin_type : @syntax.Tag = @syntax.Tag::new(Type).add(Builtin)

///|
let client : @syntax.Tag = keyword.add(Builtin)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  config : Config
  mut pos : Int32
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$') || c >= 0x80
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Line::get(self : Line, i : Int32) -> UInt16? {
  if i >= 0 && i < self.text.length() {
    Some(self.text[i])
  } else {
    None
  }
}

///|
fn Line::push(self : Line, start : Int32, end : Int32, t : @syntax.Tag) -> Unit {
  self.sink.push(start, end, t)
  self.pos = end
}

///|
fn Line::run(self : Line, state : State) -> State {
  let mut state = state
  let n = self.text.length()
  while true {
    match state {
      Comment(depth) => state = self.block_comment(depth)
      Quoted(quote, backslashes) =>
        state = self.string_body(self.pos, quote, backslashes)
      Code => ()
    }
    guard state is Code && self.pos < n else { break }
    state = self.token()
  }
  state
}

///|
/// A nested block comment from `pos`. Returns `Code` once it closes.
fn Line::block_comment(self : Line, depth : Int32) -> State {
  let text = self.text
  let n = text.length()
  let start = self.pos
  let mut depth = depth
  let mut i = start
  while i < n {
    if text[i] == '/' && i + 1 < n && text[i + 1] == '*' {
      depth += 1
      i += 2
    } else if text[i] == '*' && i + 1 < n && text[i + 1] == '/' {
      depth -= 1
      i += 2
      if depth == 0 {
        self.push(start, i, comment)
        return Code
      }
    } else {
      i += 1
    }
  }
  self.push(start, n, comment)
  Comment(depth)
}

///|
/// A string body from `start` (just past its opening quote or at the line
/// start) to its closing quote. A doubled quote is an escaped quote.
fn Line::string_body(
  self : Line,
  start : Int32,
  quote : UInt16,
  backslashes : Bool,
) -> State {
  let text = self.text
  let n = text.length()
  let mut run = self.pos.min(start)
  let mut i = start
  while i < n {
    let c = text[i]
    if c == quote {
      if i + 1 < n && text[i + 1] == quote {
        self.sink.push(run, i, string)
        self.sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      self.push(run, i + 1, string)
      return Code
    }
    if c == '\\' && backslashes && i + 1 < n {
      self.sink.push(run, i, string)
      self.sink.push(i, i + 2, escape)
      i += 2
      run = i
      continue
    }
    i += 1
  }
  self.push(run, n, string)
  Quoted(quote, backslashes)
}

///|
/// Open a string whose opening quote is at `quote_at`, with any prefix
/// from `pos`.
fn Line::string(self : Line, quote_at : Int32, backslashes : Bool) -> State {
  let quote = self.text[quote_at]
  self.string_body(quote_at + 1, quote, backslashes)
}

///|
/// One token at `pos`, which is not inside a comment or a string.
fn Line::token(self : Line) -> State {
  let d = self.config.dialect
  let text = self.text
  let n = text.length()
  let start = self.pos
  let c = text[start]
  let next = self.get(start + 1)
  match c {
    ' ' | '\t' => {
      self.pos += 1
      return Code
    }
    '-' if next == Some('-') &&
      (
        !d.dash_comment_space ||
        self.get(start + 2) is (None | Some(' ' | '\t'))
      ) => {
      self.push(start, n, comment)
      return Code
    }
    '#' if d.hash_comments => {
      self.push(start, n, comment)
      return Code
    }
    '/' if next == Some('/') && d.slash_comments => {
      self.push(start, n, comment)
      return Code
    }
    '/' if next == Some('*') => {
      self.pos = start + 2
      // Push the opener with the body so the two merge.
      self.sink.push(start, start + 2, comment)
      return self.block_comment(1)
    }
    '\'' => return self.string(start, d.backslash_escapes)
    '"' if d.double_quote_strings && !d.identifier_quotes.contains_char('"') =>
      return self.string(start, d.backslash_escapes)
    '[' if d.bracket_identifiers => {
      self.quoted_identifier(start, ']')
      return Code
    }
    '\\' if d.client_commands => {
      match next {
        Some('N') => self.push(start, start + 2, keyword)
        Some('a'..<='z' | 'A'..<='Z' | '.' | '#' | '!' | '?') =>
          self.push(start, start + 2, client)
        _ => self.pos = start + 1
      }
      return Code
    }
    '?' if self.get(start + 1) is (None | Some(' ' | '\t' | ';' | ',' | ')')) => {
      // A positional parameter.
      self.push(start, start + 1, variable)
      return Code
    }
    _ => ()
  }
  if d.identifier_quotes.contains_char(c.to_int().unsafe_to_char()) {
    self.quoted_identifier(start, c)
    return Code
  }
  if d.variable_sigils.contains_char(c.to_int().unsafe_to_char()) &&
    self.variable(start) {
    return Code
  }
  if is_digit(c) || (c == '.' && d.zeroless_floats && next is Some('0'..<='9')) {
    self.number(start)
    return Code
  }
  if c == '.' {
    self.push(start, start + 1, punctuation)
    // The name after a dot is a member: a column or a table.
    let end = self.word_end(self.pos)
    if end > self.pos && !is_digit(self.text[self.pos]) {
      self.push(
        self.pos,
        end,
        if self.get(end) == Some('(') {
          function
        } else {
          property
        },
      )
    }
    return Code
  }
  if d.brackets.contains_char(c.to_int().unsafe_to_char()) {
    self.push(start, start + 1, punctuation)
    return Code
  }
  if d.operator_chars.contains_char(c.to_int().unsafe_to_char()) {
    let mut end = start + 1
    while self.get(end) is Some(o) &&
          d.operator_chars.contains_char(o.to_int().unsafe_to_char()) &&
          !d.brackets.contains_char(o.to_int().unsafe_to_char()) &&
          !self.comment_at(end) {
      end += 1
    }
    self.push(start, end, operator)
    return Code
  }
  if d.punctuation.contains_char(c.to_int().unsafe_to_char()) {
    self.push(start, start + 1, punctuation)
    return Code
  }
  let end = self.word_end(start)
  if end == start {
    self.pos = start + 1
    return Code
  }
  self.word(start, end)
}

///|
/// Whether a comment starts at `i`, in this dialect.
fn Line::comment_at(self : Line, i : Int32) -> Bool {
  let d = self.config.dialect
  match (self.get(i), self.get(i + 1)) {
    (Some('-'), Some('-')) =>
      !d.dash_comment_space || self.get(i + 2) is (None | Some(' ' | '\t'))
    (Some('/'), Some('*')) => true
    (Some('/'), Some('/')) => d.slash_comments
    (Some('#'), _) => d.hash_comments
    _ => false
  }
}

///|
fn Line::word_end(self : Line, from : Int32) -> Int32 {
  let mut end = from
  while self.get(end) is Some(c) && is_word(c) {
    end += 1
  }
  end
}

///|
/// A word, or a prefixed literal: `N'...'`, `_utf8'...'`, `E'...'`,
/// `x'1F'`, `b'101'`.
fn Line::word(self : Line, start : Int32, end : Int32) -> State {
  let d = self.config.dialect
  let word = self.text[start:end].to_lower().to_owned()
  let quote = self.get(end)
  if quote is Some('\'' | '"') {
    let single = quote == Some('\'')
    // Whether this quote delimits strings, as in `token`.
    let string_quote = single ||
      (d.double_quote_strings && !d.identifier_quotes.contains_char('"'))
    match word {
      "n" if d.n_char_cast && string_quote =>
        return self.string(end, d.backslash_escapes)
      "e" if d.escape_constants && string_quote => return self.string(end, true)
      "x" if d.hex_numbers && single => return self.quoted_number(start, end)
      "b" if d.binary_numbers && single => return self.quoted_number(start, end)
      _ if d.charset_cast &&
        string_quote &&
        word.has_prefix("_") &&
        word.length() > 1 => return self.string(end, d.backslash_escapes)
      _ => ()
    }
  }
  let t = match self.config.words.get(word) {
    Some(t) => t
    None => if quote == Some('(') { function } else { variable }
  }
  self.push(start, end, t)
  Code
}

///|
/// `x'1F'` or `b'101'`, from the prefix at `start`.
fn Line::quoted_number(self : Line, start : Int32, quote_at : Int32) -> State {
  let mut end = quote_at + 1
  while self.get(end) is Some(c) && c != '\'' {
    end += 1
  }
  let end = if end < self.text.length() { end + 1 } else { end }
  self.push(start, end, number)
  Code
}

///|
/// An identifier quoted from `start` to `close`. Without a closing
/// quote on the line, only the quote is consumed.
fn Line::quoted_identifier(self : Line, start : Int32, close : UInt16) -> Unit {
  let mut i = start + 1
  while i < self.text.length() {
    if self.text[i] == close {
      if self.get(i + 1) == Some(close) && close != ']' {
        i += 2
        continue
      }
      self.push(start, i + 1, variable)
      return
    }
    i += 1
  }
  self.pos = start + 1
}

///|
/// A variable or named parameter at a sigil: `@name`, `@@global.name`,
/// `@'quoted'`, `:name`, `$1`. Returns false when no name follows.
fn Line::variable(self : Line, start : Int32) -> Bool {
  let mut i = start + 1
  if self.text[start] == '@' && self.get(i) == Some('@') {
    i += 1
    for scope in ["session.", "local.", "global."] {
      if self.text[i:].has_prefix(scope) {
        i += scope.length()
        break
      }
    }
  }
  match self.get(i) {
    Some('\'' | '"' | '`' as quote) => {
      let mut end = i + 1
      while self.get(end) is Some(c) && c != quote {
        end += 1
      }
      guard end < self.text.length() else { return false }
      self.push(start, end + 1, variable)
      true
    }
    _ => {
      let mut end = i
      while self.get(end) is Some(c) && (is_word(c) || c == '.') {
        end += 1
      }
      guard end > i else { return false }
      self.push(start, end, variable)
      true
    }
  }
}

///|
/// A number at `start`: decimal with an optional fraction and exponent,
/// and in some dialects `0x1F`, `0b101`, `.5` or `5.`.
fn Line::number(self : Line, start : Int32) -> Unit {
  let d = self.config.dialect
  let rest = self.text[start:]
  let special = lexmatch rest with longest {
    (re"^0[xX][0-9a-fA-F]+" as s, after=_) =>
      if d.hex_numbers {
        s.length()
      } else {
        0
      }
    (re"^0b[01]+" as s, after=_) =>
      if d.binary_numbers {
        s.length()
      } else {
        0
      }
    _ => 0
  }
  let length = if special > 0 {
    special
  } else {
    lexmatch rest with longest {
      (re"^[0-9]*\.[0-9]+(?:[eE][+\-]?[0-9]+)?" as s, after=_) => s.length()
      (re"^[0-9]+\.(?:[eE][+\-]?[0-9]+)?" as s, after=_) =>
        if d.decimalless_floats {
          s.length()
        } else {
          s.find(".").unwrap()
        }
      (re"^[0-9]+(?:[eE][+\-]?[0-9]+)?" as s, after=_) => s.length()
      _ => 1
    }
  }
  self.push(start, start + length, number)
}
