///|
/// Clojure as a `Mode[State]`. A string can span lines, and so can a form
/// discarded with `#_`, whose bracket depth the state counts.
///
/// Within a line: the symbol after `(` is a call, styled as a keyword for
/// special forms and core macros and as a function otherwise; the name
/// after `def`, `defn` and the like is a declaration; `ns/` before a name
/// is a qualifier; `clojure.core` names are built in. `:keywords` are
/// read-only variables, `nil`, `true` and `false` are keywords, `\c` is a
/// character and `#"re"` a regular expression.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "clojure",
    initial={ context: Code, parameters: false, },
    tokenize_line~,
  )
}

///|
/// The Clojure mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  context : Context
  /// A `fn` or `defn` form still waits for its parameter vector, which
  /// usually comes a line or two after the name.
  parameters : Bool
}

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
priv enum Context {
  Code
  /// Inside a string.
  Text
  /// Inside a regular expression.
  Pattern
  /// Inside a form discarded with `#_`, `depth` brackets deep; at depth 0
  /// the next form is discarded. `text` is a string open inside it.
  Discard(depth~ : Int32, text~ : Bool)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
/// Scan a string or regular expression from `at` to its closing quote.
/// Escapes are styled only in strings. Returns where the code resumes and
/// whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let end = if i + 1 < n { i + 2 } else { n }
      sink.push(i, end, if tag == string { escape } else { tag })
      i = end
      continue
    }
    sink.push(i, i + 1, tag)
    i += 1
    if line[i - 1] == '"' {
      return (i, true)
    }
  }
  (n, false)
}

///|
/// Where a string that starts at `at` closes, or the end of the line, and
/// whether it closed there.
fn skip_string(line : StringView, at : Int32) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    match line[i] {
      '\\' => i += 2
      '"' => return (i + 1, true)
      _ => i += 1
    }
  }
  (n, false)
}

///|
fn is_delimiter(c : UInt16) -> Bool {
  c is (' ' | '\t' | ',' | '(' | ')' | '[' | ']' | '{' | '}' | '"' | ';')
}

///|
/// Whether `token` is only reader prefixes, such as `#` or `#?`, which
/// belong to the form after them.
fn is_prefix(token : StringView) -> Bool {
  token.iter().all(c => c is ('#' | '\'' | '`' | '~' | '@' | '^' | '?'))
}

///|
/// Scan a discarded form from `at`, `depth` brackets deep, inside a string
/// when `text`. Returns where the code resumes and what is open.
fn discard(
  line : StringView,
  at : Int32,
  depth : Int32,
  text : Bool,
  sink : @syntax.TokenSink,
) -> (Int32, Context) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  if text {
    let (end, closed) = skip_string(line, at)
    if !closed {
      sink.push(at, n, comment)
      return (n, Discard(depth~, text=true))
    }
    i = end
    if depth == 0 {
      sink.push(at, i, comment)
      return (i, Code)
    }
  }
  while i < n {
    match line[i] {
      ' ' | '\t' | ',' if depth == 0 => i += 1
      '(' | '[' | '{' => {
        depth += 1
        i += 1
      }
      ')' | ']' | '}' => {
        if depth == 0 {
          // Nothing left to discard in this form.
          sink.push(at, i, comment)
          return (i, Code)
        }
        depth -= 1
        i += 1
        if depth == 0 {
          sink.push(at, i, comment)
          return (i, Code)
        }
      }
      '"' => {
        let (end, closed) = skip_string(line, i + 1)
        if !closed {
          sink.push(at, n, comment)
          return (n, Discard(depth~, text=true))
        }
        i = end
        if depth == 0 {
          sink.push(at, i, comment)
          return (i, Code)
        }
      }
      ';' => {
        sink.push(at, n, comment)
        return (n, Discard(depth~, text=false))
      }
      // A character such as `\"` or `\(`.
      '\\' if depth > 0 => i += 2
      _ =>
        if depth == 0 {
          // A form without brackets, such as a symbol or character: to its
          // end. Reader prefixes belong to the form after them.
          let start = i
          i = (i + (if line[i] == '\\' { 2 } else { 1 })).min(n)
          while i < n && !is_delimiter(line[i]) {
            i += 1
          }
          if i < n && is_prefix(line[start:i]) {
            continue
          }
          sink.push(at, i, comment)
          return (i, Code)
        } else {
          i += 1
        }
    }
  }
  sink.push(at, n, comment)
  (n, Discard(depth~, text=false))
}

///|
/// What a definition form declares.
fn declares(word : StringView) -> @syntax.Tag? {
  match word {
    "defn" | "defn-" | "defmacro" | "defmulti" | "defmethod" | "definline" =>
      Some(function.add(Declaration))
    "def" | "defonce" => Some(variable.add(Declaration))
    "defrecord" | "deftype" | "defprotocol" | "definterface" | "defstruct" =>
      Some(type_.add(Declaration))
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut pending = state.parameters
  let start = match state.context {
    Code => 0
    Text =>
      match quoted(line, 0, string, sink) {
        (end, true) => end
        _ => return state
      }
    Pattern =>
      match quoted(line, 0, regexp, sink) {
        (end, true) => end
        _ => return state
      }
    Discard(depth~, text~) =>
      match discard(line, 0, depth, text, sink) {
        (end, Code) => end
        (_, next) => return { ..state, context: next, }
      }
  }
  // The token before was an opening parenthesis: the next symbol is called.
  let mut head = false
  // What the definition form before declares.
  let mut declaring : @syntax.Tag? = None
  // Brackets open on this line, counted from its start.
  let mut depth = 0
  // The depth of the open parameter vector: symbols in it are bound.
  let mut parameters : Int32? = None
  for at = start, view = line[start:] {
    let called = head
    head = false
    let defining = declaring
    declaring = None
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f,]+" as s, after=rest) => {
        head = called
        declaring = defining
        continue at + s.length(), rest
      }
      (re"^;.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, closed) = quoted(line, at + 1, string, sink)
        guard closed else { return { context: Text, parameters: pending, } }
        continue end, line[end:]
      }
      (re"^#\"", after=_) => {
        sink.push(at, at + 2, regexp)
        let (end, closed) = quoted(line, at + 2, regexp, sink)
        guard closed else { return { context: Pattern, parameters: pending, } }
        continue end, line[end:]
      }
      (re"^#_", after=_) => {
        sink.push(at, at + 2, comment)
        let (end, next) = discard(line, at + 2, 0, false, sink)
        guard next is Code else {
          return { context: next, parameters: pending, }
        }
        continue end, line[end:]
      }
      (re"^[(]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        head = parameters is None
        continue at + 1, rest
      }
      (re"^#[(]", after=rest) => {
        sink.push(at, at + 1, meta)
        sink.push(at + 1, at + 2, punctuation)
        depth += 1
        head = true
        continue at + 2, rest
      }
      (re"^[\[{]" as c, after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        if pending && c == '[' && parameters is None {
          parameters = Some(depth)
          pending = false
        }
        continue at + 1, rest
      }
      (re"^[\]})]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth -= 1
        if parameters is Some(p) && depth < p {
          parameters = None
        }
        continue at + 1, rest
      }
      (
        re"^(?:~@|#'|#\?@|#\?|#[a-zA-Z][a-zA-Z0-9.\-]*|[#'`~@\^])" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (
        re"^\\(?:newline|space|tab|formfeed|backspace|return|u[0-9a-fA-F]{4}|o[0-7]{1,3}|.)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, string)
        continue end, rest
      }
      (
        re"^[+\-]?(?:0[xX][0-9a-fA-F]+|[0-9]+[rR][0-9a-zA-Z]+|[0-9]+/[0-9]+|[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?)[NM]?" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (
        re"^::?[a-zA-Z0-9*+!\-_'?<>=/.:#&%$|\u{a1}-\u{10ffff}]+" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, variable.add(Readonly))
        continue end, rest
      }
      (
        re"^[a-zA-Z*+!\-_?<>=/.&%$|\u{a1}-\u{10ffff}][a-zA-Z0-9*+!\-_'?<>=/.:#&%$|\u{a1}-\u{10ffff}]*" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        // `ns/name`: the namespace qualifies the name.
        let (at, s) = match s.find("/") {
          Some(i) if i > 0 && i + 1 < s.length() => {
            sink.push(at, at + i + 1, meta)
            (at + i + 1, s[i + 1:])
          }
          _ => (at, s)
        }
        let tag = if defining is Some(tag) {
          tag
        } else if s is ("nil" | "true" | "false") {
          keyword
        } else if called && keyword_word(s) {
          declaring = declares(s)
          pending = s
            is ("fn" | "fn*" | "defn" | "defn-" | "defmacro" | "defmethod")
          keyword
        } else if s is ("&" | "&form" | "&env") {
          keyword
        } else if parameters is Some(_) {
          variable.add(Declaration)
        } else if s[0] is ('A'..<='Z') && !called {
          type_
        } else if builtin_word(s) {
          if called {
            function.add(Builtin)
          } else {
            variable.add(Builtin)
          }
        } else if called {
          function
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
    }
  }
  { context: Code, parameters: pending, }
}
