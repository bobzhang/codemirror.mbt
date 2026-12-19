///|
/// Elm as a `Mode[State]`. A nested `{- -}` comment, a `"""` string and a
/// `[glsl| |]` shader can span lines; the state says which is open and,
/// for a comment, how deep.
///
/// Within a line: a lowercase name at column 0 or right after `let` is a
/// declaration, the name after `type` or `type alias` is a type
/// declaration, `M.` before a name is a module qualifier, and the core
/// types and constructors are built in. `{-| -}` is a doc comment.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("elm", initial=Code, tokenize_line~)
}

///|
/// The Elm mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `{- -}` comment, `depth` levels deep.
  Comment(doc~ : Bool, depth~ : Int32)
  /// Inside a `"""` string.
  Triple
  /// Inside a `[glsl| |]` shader.
  Glsl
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
/// Scan a block comment from `at`, `depth` levels deep.
fn block(
  line : StringView,
  at : Int32,
  doc : Bool,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let tag = if doc { doc_comment } else { comment }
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
        sink.push(at, i, tag)
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, tag)
  (n, Comment(doc~, depth~))
}

///|
/// The length of the escape sequence at the start of `view`, a backslash.
fn escape_length(view : StringView) -> Int32 {
  lexmatch view with longest {
    (re"^\\u[{][0-9a-fA-F]+[}]" as s, after=_) => s.length()
    (re"^\\." as s, after=_) => s.length()
    _ => 1
  }
}

///|
/// Scan string contents from `at` up to `quote`. Returns where the code
/// resumes and whether the string closed.
fn quoted(
  line : StringView,
  at : Int32,
  quote : String,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let size = escape_length(line[i:])
      sink.push(i, i + size, escape)
      i += size
      continue
    }
    if line[i:].has_prefix(quote) {
      sink.push(i, i + quote.length(), string)
      return (i + quote.length(), true)
    }
    sink.push(i, i + 1, string)
    i += 1
  }
  (n, false)
}

///|
/// Scan a shader from `at` up to `|]`.
fn shader(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  match line[at:].find("|]") {
    Some(i) => {
      sink.push(at, at + i + 2, string)
      (at + i + 2, Code)
    }
    None => {
      sink.push(at, line.length(), string)
      (line.length(), Glsl)
    }
  }
}

///|
fn keyword_word(word : StringView) -> Bool {
  word
  is ("if"
  | "then"
  | "else"
  | "case"
  | "of"
  | "let"
  | "in"
  | "type"
  | "alias"
  | "module"
  | "where"
  | "import"
  | "exposing"
  | "as"
  | "port"
  | "effect"
  | "_")
}

///|
/// The core library's types and constructors.
fn builtin_type(word : StringView) -> Bool {
  word
  is ("Int"
  | "Float"
  | "Bool"
  | "String"
  | "Char"
  | "List"
  | "Maybe"
  | "Result"
  | "Never"
  | "Order"
  | "Cmd"
  | "Sub"
  | "True"
  | "False"
  | "Just"
  | "Nothing"
  | "Ok"
  | "Err"
  | "LT"
  | "EQ"
  | "GT")
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Comment(doc~, depth~) =>
      match block(line, 0, doc, depth, sink) {
        (end, Code) => end
        (_, next) => return next
      }
    Triple =>
      match quoted(line, 0, "\"\"\"", sink) {
        (end, true) => end
        (_, false) => return Triple
      }
    Glsl =>
      match shader(line, 0, sink) {
        (end, Code) => end
        (_, next) => return next
      }
  }
  // What the keyword before the next name asks of it.
  let mut type_name = false
  let mut binding = false
  for at = start, view = line[start:] {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => continue at + s.length(), rest
      (re"^--.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^[{]-\|", after=_) => {
        let (end, next) = block(line, at, true, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^[{]-", after=_) => {
        let (end, next) = block(line, at, false, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\[glsl\|", after=_) => {
        sink.push(at, at + 6, string)
        let (end, next) = shader(line, at + 6, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\"\"\"", after=_) => {
        sink.push(at, at + 3, string)
        let (end, closed) = quoted(line, at + 3, "\"\"\"", sink)
        guard closed else { return Triple }
        continue end, line[end:]
      }
      (re"^[\"']" as q, after=_) => {
        sink.push(at, at + 1, string)
        let (end, _) = quoted(line, at + 1, q.to_string(), sink)
        continue end, line[end:]
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (re"^[A-Z][a-zA-Z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        if rest is ['.', c, ..] && c is ('a'..<='z' | 'A'..<='Z' | '_') {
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
      (re"^[a-z_][a-zA-Z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        let after_dot = at > 0 && line[at - 1] == '.'
        if !after_dot && keyword_word(s) {
          sink.push(at, end, keyword)
          if s != "alias" {
            type_name = s == "type"
          }
          binding = s == "let"
          continue end, rest
        }
        let tag = if at == 0 || binding {
          variable.add(Declaration)
        } else {
          variable
        }
        binding = false
        type_name = false
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^[\-!#$%&*+./<=>?@\\^|~:]+" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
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
