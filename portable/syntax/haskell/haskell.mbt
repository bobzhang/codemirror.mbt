///|
/// Haskell as a `Mode[State]`. Two things outlive a line: a block comment
/// or pragma, whose nesting depth the state counts, and a string gap, a
/// string broken with `\` at the end of one line and resumed with `\` on
/// the next.
///
/// Within a line: a lowercase name that starts a line at column 0 is a
/// declaration, the name after `data`, `newtype`, `type` or `class` is a
/// type declaration, `M.` before a name is a module qualifier, and the
/// Prelude's names are built in. `-- |` and `{-| -}` are Haddock comments.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("haskell", initial=Code, tokenize_line~)
}

///|
/// The Haskell mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `{- -}` comment or `{-# #-}` pragma, `depth` levels deep.
  Block(kind~ : Block, depth~ : Int32)
  /// Between the two backslashes of a string gap.
  StringGap
}

///|
#derive(Eq, Hash, Debug)
priv enum Block {
  Comment
  Doc
  Pragma
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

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
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
fn Block::tag(self : Block) -> @syntax.Tag {
  match self {
    Comment => comment
    Doc => doc_comment
    Pragma => meta
  }
}

///|
/// Scan a block comment from `at`, `depth` levels deep. Returns where the
/// code resumes and the state: `Code` once the comment closes.
fn block(
  line : StringView,
  at : Int32,
  kind : Block,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '{' && i + 1 < n && line[i + 1] == '-' {
      depth += 1
      i += 2
    } else if line[i] == '-' && i + 1 < n && line[i + 1] == '}' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, kind.tag())
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, kind.tag())
  (n, Block(kind~, depth~))
}

///|
/// The length of the escape sequence that starts `view`, a backslash.
fn escape_length(view : StringView) -> Int32 {
  lexmatch view with longest {
    (
      re"^\\(?:x[0-9a-fA-F]+|o[0-7]+|[0-9]+|\^[A-Z@\[\\\]\^_]|NUL|SOH|STX|ETX|EOT|ENQ|ACK|BEL|BS|HT|LF|VT|FF|CR|SO|SI|DLE|DC1|DC2|DC3|DC4|NAK|SYN|ETB|CAN|EM|SUB|ESC|FS|GS|RS|US|SP|DEL)" as s,
      after=_,
    ) => s.length()
    (re"^\\." as s, after=_) => s.length()
    _ => 1
  }
}

///|
/// Scan string contents from `at`, just after an opening quote or a gap's
/// closing backslash. Returns where the code resumes and the state:
/// `StringGap` when a backslash ends the line.
fn string_body(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut i = at
  while i < n {
    match line[i] {
      '"' => {
        sink.push(i, i + 1, string)
        return (i + 1, Code)
      }
      '\\' => {
        // A gap: backslash, white space, backslash.
        let mut j = i + 1
        while j < n && line[j] is (' ' | '\t') {
          j += 1
        }
        if j == n {
          sink.push(i, i + 1, escape)
          return (n, StringGap)
        }
        if j > i + 1 && line[j] == '\\' {
          sink.push(i, i + 1, escape)
          sink.push(j, j + 1, escape)
          i = j + 1
          continue
        }
        let size = escape_length(line[i:])
        sink.push(i, i + size, escape)
        i += size
      }
      _ => {
        let start = i
        while i < n && !(line[i] is ('"' | '\\')) {
          i += 1
        }
        sink.push(start, i, string)
      }
    }
  }
  // An unclosed string ends with its line.
  (n, Code)
}

///|
/// Resume a string after a gap: white space, then a backslash.
fn resume_gap(line : StringView, sink : @syntax.TokenSink) -> (Int32, State) {
  let n = line.length()
  let mut i = 0
  while i < n && line[i] is (' ' | '\t') {
    i += 1
  }
  if i == n {
    return (n, StringGap)
  }
  if line[i] == '\\' {
    sink.push(i, i + 1, escape)
    return string_body(line, i + 1, sink)
  }
  // A malformed gap: the string is over.
  (i, Code)
}

///|
fn keyword_word(word : StringView) -> Bool {
  word
  is ("case"
  | "class"
  | "data"
  | "default"
  | "deriving"
  | "do"
  | "else"
  | "foreign"
  | "if"
  | "import"
  | "in"
  | "infix"
  | "infixl"
  | "infixr"
  | "instance"
  | "let"
  | "module"
  | "newtype"
  | "of"
  | "then"
  | "type"
  | "where"
  | "_")
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let (start, state) = match state {
    Code => (0, Code)
    Block(kind~, depth~) => block(line, 0, kind, depth, sink)
    StringGap => resume_gap(line, sink)
  }
  guard state is Code else { return state }
  // The first token of the line, and what it said.
  let mut first = true
  let mut import_line = false
  let mut type_name = false
  // After `let` or `where`, the next lowercase name is bound.
  let mut binding = false
  for at = start, view = line[start:] {
    let leading = first
    first = false
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => {
        first = leading
        continue at + s.length(), rest
      }
      (re"^[{]-#", after=_) => {
        let (end, next) = block(line, at, Pragma, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^[{]-\|", after=_) => {
        let (end, next) = block(line, at, Doc, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^[{]-", after=_) => {
        let (end, next) = block(line, at, Comment, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, next) = string_body(line, at + 1, sink)
        guard next is Code else { return next }
        type_name = false
        continue end, line[end:]
      }
      (re"^'(?:[^'\\]|\\(?:'|[^']+))'" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, at + 1, string)
        if s[1] == '\\' {
          sink.push(at + 1, end - 1, escape)
        } else {
          sink.push(at + 1, end - 1, string)
        }
        sink.push(end - 1, end, string)
        continue end, rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (re"^[A-Z][a-zA-Z0-9_'\u{a1}-\u{10ffff}]*" as s, after=rest) => {
        let end = at + s.length()
        // `M.name` and `M.+`: a module qualifier.
        if rest is ['.', c, ..] && c is ('a'..<='z' | 'A'..<='Z' | '_') {
          sink.push(at, end + 1, meta)
          continue end + 1, rest[1:]
        }
        if rest is ['.', c, ..] && c != '.' && is_symbol(c) {
          sink.push(at, end + 1, meta)
          continue end + 1, rest[1:]
        }
        let tag = if type_name {
          type_.add(Declaration)
        } else if builtin_type(s) {
          type_.add(Builtin)
        } else {
          type_
        }
        type_name = false
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^[a-z_][a-zA-Z0-9_'\u{a1}-\u{10ffff}]*" as s, after=rest) => {
        let end = at + s.length()
        let after_qualifier = at > 0 &&
          line[at - 1] == '.' &&
          at >= 2 &&
          line[at - 2] != '.'
        if !after_qualifier && keyword_word(s) {
          sink.push(at, end, keyword)
          if leading && s == "import" {
            import_line = true
          }
          // `type instance F` and `data instance D` name their type after
          // `instance`.
          type_name = s is ("data" | "newtype" | "type" | "class") ||
            (type_name && s == "instance")
          binding = s is ("let" | "where")
          continue end, rest
        }
        if import_line && s is ("qualified" | "as" | "hiding") {
          sink.push(at, end, keyword)
          continue end, rest
        }
        if type_name && s is ("family" | "instance") {
          sink.push(at, end, keyword)
          continue end, rest
        }
        type_name = false
        let tag = if (leading && at == 0) || binding {
          variable.add(Declaration)
        } else if builtin_function(s) {
          @syntax.Tag::new(Function).add(Builtin)
        } else if builtin_value(s) {
          variable.add(Builtin)
        } else {
          variable
        }
        binding = false
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^`[a-zA-Z_][a-zA-Z0-9_'.]*`" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^[\-!#$%&*+./<=>?@\\^|~:]+" as s, after=rest) => {
        let end = at + s.length()
        // Two or more dashes and nothing else start a line comment.
        if s.length() >= 2 && s.iter().all(c => c == '-') {
          let tag = if rest is [' ', '|' | '^', ..] {
            doc_comment
          } else {
            comment
          }
          sink.push(at, line.length(), tag)
          break
        }
        sink.push(at, end, operator)
        binding = false
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
    }
  }
  Code
}

///|
fn is_symbol(c : Char) -> Bool {
  c
  is ('-'
  | '!'
  | '#'
  | '$'
  | '%'
  | '&'
  | '*'
  | '+'
  | '/'
  | '<'
  | '='
  | '>'
  | '?'
  | '@'
  | '\\'
  | '^'
  | '|'
  | '~'
  | ':')
}
