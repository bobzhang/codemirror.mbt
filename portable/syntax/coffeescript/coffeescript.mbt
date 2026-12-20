///|
/// A language of the CoffeeScript family. LiveScript adds dashed names
/// (`is-array`), `/* */` comments, `\word` and `<[ word list ]>` strings,
/// radix numbers (`16rFF`), the `!` call (`require! fs`), and more
/// operators and keywords.
#derive(Eq, Debug)
pub(all) enum Dialect {
  CoffeeScript
  LiveScript
}

///|
/// CoffeeScript or LiveScript as a `Mode[State]`.
///
/// The state is the multi-line token a line ends in: a block comment, a
/// string (single-quoted and double-quoted strings may span lines), a
/// heredoc (`'''`, `"""`), a heregex (`///` in CoffeeScript, `//` in
/// LiveScript), embedded JavaScript between backticks, or a LiveScript
/// `<[ ]>` word list. `#{}` interpolation is read within a line.
///
/// Within a line, a name after `.` is a property, a name before `:` is a
/// property being defined (or a function, when a `->` follows), a name
/// assigned a function is a function declaration, and a name called with
/// `(` or with an argument after a space is a function. `@name` is a
/// property of `this`, and the name after `class` or `new` is a type. `/`
/// starts a regular expression where a value cannot end.
pub fn mode(dialect~ : Dialect = CoffeeScript) -> @syntax.Mode[State] {
  let name = match dialect {
    CoffeeScript => "coffeescript"
    LiveScript => "livescript"
  }
  @syntax.Mode::new(name, initial=Code, tokenize_line=(line, state, sink) => {
    let lexer = Lexer::{
      dialect,
      line,
      sink,
      prev_value: false,
      expect: Nothing,
    }
    lexer.run(state)
  }).with_folding(
    match dialect {
      CoffeeScript =>
        [
          Indentation,
          BlockComments("###", "###", nested=false),
          LineComments("#", docs=None),
          Regions(prefix="#", start="region", end="endregion"),
        ]
      LiveScript =>
        [
          Indentation,
          BlockComments("/*", "*/", nested=false),
          LineComments("#", docs=None),
          Regions(prefix="#", start="region", end="endregion"),
        ]
    },
  )
}

///|
/// The multi-line token a line ends in.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// `### ... ###`, or `/* ... */` in LiveScript.
  BlockComment
  /// A string with this quote, `'` or `"`.
  Str(UInt16)
  /// A heredoc with this quote, `'''` or `"""`.
  Heredoc(UInt16)
  /// A heregex.
  Heregex
  /// Embedded JavaScript between backticks.
  JavaScript
  /// A LiveScript word list, `<[ ... ]>`.
  WordList
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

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
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// `true`, `null`, `yes` and the like.
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
/// `this`, `@`, and LiveScript's `it`.
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
/// What the next name means, from the keyword before it.
priv enum Expect {
  Nothing
  /// After `class`: the class being declared.
  ClassName
  /// After `extends` or `new`: a type.
  TypeName
}

///|
priv struct Lexer {
  dialect : Dialect
  line : StringView
  sink : @syntax.TokenSink
  /// The last token could end a value, so `/` divides.
  mut prev_value : Bool
  mut expect : Expect
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '$') || c >= 0x80
}

///|
fn is_name(c : UInt16) -> Bool {
  is_name_start(c) || is_digit(c)
}

///|
fn Lexer::skip_spaces(self : Lexer, from : Int32) -> Int32 {
  let mut i = from
  while i < self.line.length() && is_space(self.line[i]) {
    i += 1
  }
  i
}

///|
/// The end of a name at `at`. LiveScript names may have inner dashes
/// followed by a letter: `is-array`.
fn Lexer::name_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  let n = line.length()
  guard at < n && is_name_start(line[at]) else { return at }
  let mut end = at + 1
  while end < n {
    if is_name(line[end]) {
      end += 1
    } else if self.dialect is LiveScript &&
      line[end] == '-' &&
      end + 1 < n &&
      line[end + 1] is ('a'..<='z' | 'A'..<='Z') {
      end += 1
    } else {
      break
    }
  }
  end
}

///|
/// The keywords of the dialect, plus the tag of a reserved word.
fn Lexer::word(self : Lexer, word : StringView) -> @syntax.Tag? {
  if words.get(word) is Some(tag) {
    return Some(tag)
  }
  match self.dialect {
    CoffeeScript =>
      match word {
        "from" | "as" => Some(keyword)
        _ => None
      }
    LiveScript => livescript_words.get(word)
  }
}

///|
/// The words both dialects share.
let words : @syntax.WordMap[@syntax.Tag] = @syntax.WordMap::new([
  (
    [
      "if", "else", "unless", "then", "switch", "when", "for", "while", "until",
      "loop", "do", "try", "catch", "finally", "return", "break", "continue", "throw",
      "new", "delete", "typeof", "class", "extends", "super", "import", "export",
      "default", "yield", "await", "debugger", "by", "of", "own",
    ],
    keyword,
  ),
  (["and", "or", "not", "is", "isnt", "in", "instanceof"], operator),
  (["true", "false", "yes", "no", "on", "off", "null", "undefined"], constant),
  (["NaN", "Infinity"], constant),
  (["this"], builtin_variable),
])

///|
/// A built-in global, such as `Math` or `Error`.
fn builtin_global(word : StringView) -> Bool {
  builtin_globals.contains(word)
}

///|
let builtin_globals : @syntax.WordSet = @syntax.WordSet::new([
  "Math", "JSON", "Object", "Array", "String", "Number", "Boolean", "Function", "RegExp",
  "Date", "Error", "TypeError", "RangeError", "ReferenceError", "SyntaxError", "EvalError",
  "URIError", "Promise", "Symbol", "Map", "Set",
])

///|
/// Tokenize the line from the start in `state`.
fn Lexer::run(self : Lexer, state : State) -> State {
  let n = self.line.length()
  let (start, state) = self.continue_token(state)
  guard state is Code else { return state }
  self.code(start, n)
}

///|
/// Continue the multi-line token `state` from the line start. Returns
/// where code resumes and the state there.
fn Lexer::continue_token(self : Lexer, state : State) -> (Int32, State) {
  let line = self.line
  let n = line.length()
  match state {
    Code => (0, Code)
    BlockComment => {
      let close = match self.dialect {
        CoffeeScript => "###"
        LiveScript => "*/"
      }
      match line.find(close) {
        Some(i) => {
          self.sink.push(0, i + close.length(), comment)
          (i + close.length(), Code)
        }
        None => {
          self.sink.push(self.skip_spaces(0), n, comment)
          (n, state)
        }
      }
    }
    Str(quote) => {
      let end = self.string_body(0, n, quote, 1)
      if end < 0 {
        (n, state)
      } else {
        self.prev_value = true
        (end, Code)
      }
    }
    Heredoc(quote) => {
      let end = self.string_body(0, n, quote, 3)
      if end < 0 {
        (n, state)
      } else {
        self.prev_value = true
        (end, Code)
      }
    }
    JavaScript | WordList => {
      let close = if state is JavaScript { "`" } else { "]>" }
      match line.find(close) {
        Some(i) => {
          self.sink.push(0, i + close.length(), string)
          self.prev_value = true
          (i + close.length(), Code)
        }
        None => {
          self.sink.push(0, n, string)
          (n, state)
        }
      }
    }
    Heregex => {
      let end = self.heregex_body(0, n)
      if end < 0 {
        (n, state)
      } else {
        self.prev_value = true
        (end, Code)
      }
    }
  }
}

///|
/// The body of a string from `from`, closed by `size` quotes. Returns the
/// end of the closing quotes, or -1 if the string runs past the line.
fn Lexer::string_body(
  self : Lexer,
  from : Int32,
  to : Int32,
  quote : UInt16,
  size : Int32,
) -> Int32 {
  let line = self.line
  let sink = self.sink
  let mut i = from
  let mut run = from
  while i < to {
    let c = line[i]
    if c == '\\' {
      sink.push(run, i, string)
      let end = if i + 1 < to { i + 2 } else { i + 1 }
      sink.push(i, end, escape)
      i = end
      run = end
      continue
    }
    if c == quote && (size == 1 || self.quotes(i, quote, size)) {
      sink.push(run, i + size, string)
      return i + size
    }
    if quote == '"' && c == '#' && i + 1 < to && line[i + 1] == '{' {
      sink.push(run, i, string)
      i = self.interpolation(i, to)
      run = i
      continue
    }
    if quote == '"' &&
      self.dialect is LiveScript &&
      c == '#' &&
      self.name_end(i + 1) > i + 1 {
      // `"#name"` interpolates a name in LiveScript.
      sink.push(run, i, string)
      sink.push(i, i + 1, punctuation)
      let end = self.name_end(i + 1)
      sink.push(i + 1, end, variable)
      i = end
      run = end
      continue
    }
    i += 1
  }
  sink.push(run, to, string)
  -1
}

///|
fn Lexer::quotes(
  self : Lexer,
  at : Int32,
  quote : UInt16,
  size : Int32,
) -> Bool {
  guard at + size <= self.line.length() else { return false }
  for i in at..<(at + size) {
    if self.line[i] != quote {
      return false
    }
  }
  true
}

///|
/// `#{...}` at `at`, its code tokenized. Returns its end.
fn Lexer::interpolation(self : Lexer, at : Int32, to : Int32) -> Int32 {
  let line = self.line
  self.sink.push(at, at + 2, punctuation)
  let mut depth = 0
  let mut close = at + 2
  let mut quote : UInt16 = 0
  while close < to {
    let c = line[close]
    if quote != 0 {
      if c == '\\' {
        close += 1
      } else if c == quote {
        quote = 0
      }
    } else if c is ('"' | '\'') {
      quote = c
    } else if c == '{' {
      depth += 1
    } else if c == '}' {
      if depth == 0 {
        break
      }
      depth -= 1
    }
    close += 1
  }
  // A backslash at the line end can step past it.
  if close > to {
    close = to
  }
  let inner = Lexer::{ ..self, prev_value: false, expect: Nothing, }
  ignore(inner.code(at + 2, close))
  if close < to {
    self.sink.push(close, close + 1, punctuation)
    close + 1
  } else {
    close
  }
}

///|
/// The body of a heregex from `from`. Returns the end of its closing
/// delimiter and flags, or -1 if it runs past the line.
fn Lexer::heregex_body(self : Lexer, from : Int32, to : Int32) -> Int32 {
  let line = self.line
  let sink = self.sink
  let delimiter = match self.dialect {
    CoffeeScript => "///"
    LiveScript => "//"
  }
  let mut i = from
  let mut run = from
  while i < to {
    let c = line[i]
    if c == '\\' {
      i += 2
      continue
    }
    if line[i:to].has_prefix(delimiter) {
      let mut end = i + delimiter.length()
      while end < to && line[end] is ('a'..<='z') {
        end += 1
      }
      sink.push(run, end, regexp)
      return end
    }
    if c == '#' && i + 1 < to && line[i + 1] == '{' {
      sink.push(run, i, regexp)
      i = self.interpolation(i, to)
      run = i
      continue
    }
    if c == '#' && (i == 0 || is_space(line[i - 1])) {
      // A comment inside an extended regular expression.
      sink.push(run, i, regexp)
      sink.push(i, to, comment)
      return -1
    }
    i += 1
  }
  sink.push(run, to, regexp)
  -1
}

///|
/// The end of a number at `at`, or `at`.
fn Lexer::number_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  let n = line.length()
  let digits = fn(from : Int32, ok : (UInt16) -> Bool) -> Int32 {
    let mut i = from
    while i < n && (ok(line[i]) || (line[i] == '_' && i > from)) {
      i += 1
    }
    i
  }
  if line[at:] is ['0', 'x' | 'X', ..] {
    return digits(at + 2, c => c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F'))
  }
  if line[at:] is ['0', 'b' | 'B', ..] {
    return digits(at + 2, c => c is ('0' | '1'))
  }
  if line[at:] is ['0', 'o' | 'O', ..] {
    return digits(at + 2, c => c is ('0'..<='7'))
  }
  let mut end = digits(at, is_digit)
  if self.dialect is LiveScript &&
    end > at &&
    end < n &&
    line[end] == 'r' &&
    end + 1 < n &&
    is_name(line[end + 1]) {
    // A radix number: `16rFF`.
    return digits(end + 1, c => is_name(c))
  }
  if end + 1 < n && line[end] == '.' && is_digit(line[end + 1]) {
    end = digits(end + 1, is_digit)
  }
  if end > at && end < n && line[end] is ('e' | 'E') {
    let mut exp = end + 1
    if exp < n && line[exp] is ('+' | '-') {
      exp += 1
    }
    if exp < n && is_digit(line[exp]) {
      end = digits(exp, is_digit)
    }
  }
  end
}

///|
/// Whether the code after `from` defines a function: optional parameters,
/// then `->` or `=>`.
fn Lexer::function_follows(self : Lexer, from : Int32) -> Bool {
  let line = self.line
  let mut i = self.skip_spaces(from)
  if i < line.length() && line[i] == '(' {
    let mut depth = 0
    while i < line.length() {
      if line[i] == '(' {
        depth += 1
      } else if line[i] == ')' {
        depth -= 1
        if depth == 0 {
          i += 1
          break
        }
      }
      i += 1
    }
    i = self.skip_spaces(i)
  }
  let rest = line[i:]
  rest.has_prefix("->") ||
  rest.has_prefix("=>") ||
  (
    self.dialect is LiveScript &&
    (rest.has_prefix("~>") || rest.has_prefix("!->") || rest.has_prefix("-->"))
  )
}

///|
/// Whether a call's argument starts at `at`, after one space: a name that
/// is not an operator word, a literal, `@` or an opening bracket.
/// `f (x)` is a call too.
fn Lexer::argument_follows(self : Lexer, at : Int32) -> Bool {
  let line = self.line
  guard at + 1 < line.length() && is_space(line[at]) && !is_space(line[at + 1]) else {
    return false
  }
  let c = line[at + 1]
  if is_name_start(c) {
    let end = self.name_end(at + 1)
    return match self.word(line[at + 1:end]) {
      Some(tag) => tag != operator && tag != keyword && tag != invalid
      None => true
    }
  }
  is_digit(c) || c is ('"' | '\'' | '@' | '[' | '{' | '(')
}

///|
/// Code over `from..to`. Returns the state at `to`.
fn Lexer::code(self : Lexer, from : Int32, to : Int32) -> State {
  let line = self.line
  let sink = self.sink
  let live = self.dialect is LiveScript
  let mut i = from
  while i < to {
    let c = line[i]
    let next : UInt16 = if i + 1 < to { line[i + 1] } else { 0 }
    if is_space(c) {
      i += 1
      continue
    }
    let value_before = self.prev_value
    self.prev_value = false
    let rest = line[i:to]
    // Comments.
    if !live && rest.has_prefix("###") && !rest.has_prefix("####") {
      match line[i + 3:to].find("###") {
        Some(offset) => {
          let end = i + 3 + offset + 3
          sink.push(i, end, comment)
          i = end
          continue
        }
        None => {
          sink.push(i, to, comment)
          return BlockComment
        }
      }
    }
    if live && rest.has_prefix("/*") {
      match line[i + 2:to].find("*/") {
        Some(offset) => {
          let end = i + 2 + offset + 2
          sink.push(i, end, comment)
          i = end
          continue
        }
        None => {
          sink.push(i, to, comment)
          return BlockComment
        }
      }
    }
    if c == '#' {
      sink.push(i, to, comment)
      return Code
    }
    // Strings.
    if rest.has_prefix("'''") || rest.has_prefix("\"\"\"") {
      sink.push(i, i + 3, string)
      let end = self.string_body(i + 3, to, c, 3)
      if end < 0 {
        return Heredoc(c)
      }
      i = end
      self.prev_value = true
      continue
    }
    if c is ('\'' | '"') {
      sink.push(i, i + 1, string)
      let end = self.string_body(i + 1, to, c, 1)
      if end < 0 {
        return Str(c)
      }
      i = end
      self.prev_value = true
      continue
    }
    if c == '`' {
      let end = match line[i + 1:to].find("`") {
        Some(offset) => i + 1 + offset + 1
        None => {
          sink.push(i, to, string)
          return JavaScript
        }
      }
      sink.push(i, end, string)
      i = end
      self.prev_value = true
      continue
    }
    if live && c == '<' && next == '[' {
      // A word list: `<[ a b ]>`.
      let end = match line[i + 2:to].find("]>") {
        Some(offset) => i + 2 + offset + 2
        None => {
          sink.push(i, to, string)
          return WordList
        }
      }
      sink.push(i, end, string)
      i = end
      self.prev_value = true
      continue
    }
    if live && c == '\\' && is_name_start(next) {
      // A backslash string: `\word`.
      let end = self.name_end(i + 1)
      sink.push(i, end, string)
      i = end
      self.prev_value = true
      continue
    }
    // Regular expressions.
    let heregex = match self.dialect {
      CoffeeScript => "///"
      LiveScript => "//"
    }
    if !value_before && rest.has_prefix(heregex) {
      sink.push(i, i + heregex.length(), regexp)
      let end = self.heregex_body(i + heregex.length(), to)
      if end < 0 {
        return Heregex
      }
      i = end
      self.prev_value = true
      continue
    }
    if !value_before && c == '/' && next != 0 && !is_space(next) && next != '/' {
      let mut end = i + 1
      let mut class = false
      while end < to {
        let d = line[end]
        if d == '\\' {
          end += 2
          continue
        }
        if d == '[' {
          class = true
        } else if d == ']' {
          class = false
        } else if d == '/' && !class {
          break
        }
        end += 1
      }
      if end < to {
        end += 1
        while end < to && line[end] is ('a'..<='z') {
          end += 1
        }
        sink.push(i, end, regexp)
        i = end
        self.prev_value = true
        continue
      }
    }
    // Numbers.
    if is_digit(c) || (c == '.' && is_digit(next) && !value_before) {
      let end = self.number_end(i)
      sink.push(i, end, number)
      i = end
      self.prev_value = true
      continue
    }
    // `@name` and `@`.
    if c == '@' {
      let end = self.name_end(i + 1)
      if end > i + 1 {
        sink.push(i, end, property)
      } else {
        sink.push(i, i + 1, builtin_variable)
      }
      i = if end > i + 1 { end } else { i + 1 }
      self.prev_value = true
      continue
    }
    // Names.
    if is_name_start(c) {
      let end = self.name_end(i)
      self.name(i, end, to)
      i = end
      if live && i < to && line[i] == '!' && !(line.get(i + 1) is Some('=')) {
        // The `!` call: `require! fs`, `f!`.
        sink.push(i, i + 1, keyword)
        i += 1
      }
      continue
    }
    // Operators and punctuation.
    let (end, tag) = self.operator(i, to)
    sink.push(i, end, tag)
    self.prev_value = tag == punctuation && line[end - 1] is (')' | ']' | '}')
    i = end
  }
  Code
}

///|
/// The name over `start..end`, styled from its keyword or its context.
fn Lexer::name(self : Lexer, start : Int32, end : Int32, to : Int32) -> Unit {
  let line = self.line
  let sink = self.sink
  let word = line[start:end]
  let after_dot = start > 0 &&
    line[start - 1] == '.' &&
    (start < 2 || line[start - 2] != '.')
  let after_colons = start > 1 && line[start - 2:start] == "::"
  self.prev_value = true
  if !after_dot && !after_colons && self.word(word) is Some(tag) {
    sink.push(start, end, tag)
    self.expect = match word {
      "class" => ClassName
      "extends" | "new" => TypeName
      _ => Nothing
    }
    self.prev_value = tag == constant || tag == builtin_variable
    return
  }
  let expect = self.expect
  self.expect = Nothing
  let next = self.skip_spaces(end)
  let colon = next < to &&
    line[next] == ':' &&
    !(next + 1 < to && line[next + 1] == ':')
  let assigned = next < to &&
    line[next] == '=' &&
    !(next + 1 < to && line[next + 1] is ('=' | '>'))
  let tag = if expect is ClassName {
    type_.add(Declaration)
  } else if expect is TypeName {
    if builtin_global(word) {
      builtin_type
    } else {
      type_
    }
  } else if colon {
    if self.function_follows(next + 1) {
      function.add(Declaration)
    } else {
      property
    }
  } else if assigned && self.function_follows(next + 1) {
    function.add(Declaration)
  } else if end < to && line[end] == '(' {
    function
  } else if self.dialect is LiveScript &&
    end < to &&
    line[end] == '!' &&
    !(end + 1 < to && line[end + 1] == '=') {
    function
  } else if self.argument_follows(end) && !after_colons {
    function
  } else if after_dot || after_colons {
    property
  } else if builtin_global(word) {
    builtin_type
  } else {
    variable
  }
  sink.push(start, end, tag)
}

///|
/// The operator or punctuation at `at`: its end and tag.
fn Lexer::operator(
  self : Lexer,
  at : Int32,
  to : Int32,
) -> (Int32, @syntax.Tag) {
  let line = self.line
  let c = line[at]
  if c is ('(' | ')' | '[' | ']' | '{' | '}' | ',' | ';') {
    return (at + 1, punctuation)
  }
  if c == ':' && !(at + 1 < to && line[at + 1] == ':') {
    return (at + 1, punctuation)
  }
  if c == '.' && !(at + 1 < to && line[at + 1] == '.') {
    return (at + 1, punctuation)
  }
  let mut end = at + 1
  // A `/` continues only an operator that starts with `/` (`/=`, `//`):
  // after `=` or `!` it starts a regular expression.
  while end < to &&
        (
          (line[end] == '/' && c == '/') ||
          line[end]
          is ('='
          | '<'
          | '>'
          | '+'
          | '-'
          | '*'
          | '%'
          | '&'
          | '|'
          | '^'
          | '!'
          | '?'
          | '~'
          | '.'
          | ':')
        ) {
    end += 1
  }
  (end, operator)
}

///|
/// The words LiveScript adds to CoffeeScript's.
let livescript_words : @syntax.WordMap[@syntax.Tag] = @syntax.WordMap::new([
  (
    [
      "let", "const", "var", "function", "case", "fallthrough", "match", "otherwise",
      "with", "where", "implements", "eval", "arguments",
    ],
    keyword,
  ),
  (["to", "til", "xor"], operator),
  (["void"], constant),
  (["it", "that"], builtin_variable),
  (
    ["package", "private", "protected", "public", "interface", "enum", "static"],
    invalid,
  ),
])
