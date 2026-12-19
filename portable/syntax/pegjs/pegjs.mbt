///|
/// PEG.js and Peggy grammars as a `Mode[State]`.
///
/// Rules, labels, literals, character classes and operators are the
/// grammar's own tokens. Code in braces (actions, predicates and the
/// initializer) is JavaScript: `resolve("javascript")` supplies its
/// tokenizer, and without one the code is a string. The grammar finds where
/// the code ends by counting braces outside JavaScript strings, comments and
/// template literals, so the embedded tokenizer never decides that; it only
/// colors the text between the braces, and its state is kept between the
/// lines of a long action.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  // Resolved on the first action, so the registry can pass its own lookup.
  let mut javascript : @syntax.Tokenizer?? = None
  fn js() -> @syntax.Tokenizer? {
    match javascript {
      Some(resolved) => resolved
      None => {
        let resolved = resolve("javascript")
        javascript = Some(resolved)
        resolved
      }
    }
  }

  @syntax.Mode::new("pegjs", initial={ comment: false, action: None, }, tokenize_line=(
    line,
    state,
    sink,
  ) => tokenize_line(line, state, sink, js))
}

///|
/// The PEG.js mode with its state erased. Its actions are strings; the
/// registry's `pegjs` highlights them as JavaScript once that is available.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts: in a grammar comment, or in an action.
#derive(Eq, Hash, Debug)
struct State {
  comment : Bool
  action : Action?
}

///|
/// An open action: its brace depth, where its JavaScript is lexically, the
/// depths of the `${` interpolations it is inside, and the embedded
/// tokenizer's state.
#derive(Eq, Hash, Debug)
priv struct Action {
  depth : Int32
  lexical : Lexical
  templates : @list.List[Int32]
  inner : @syntax.TokenizerState?
}

///|
#derive(Eq, Hash, Debug)
priv enum Lexical {
  Code
  BlockComment
  Template
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$')
}

///|
fn is_word_at(line : StringView, i : Int32) -> Bool {
  i < line.length() && is_word(line[i])
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// Whether a `/` after `word` starts a regexp rather than dividing.
fn regexp_after_word(word : StringView) -> Bool {
  word
  is ("return"
  | "typeof"
  | "case"
  | "in"
  | "of"
  | "new"
  | "delete"
  | "void"
  | "throw"
  | "instanceof"
  | "yield"
  | "await")
}

///|
/// The end of a regexp literal from `start`, its opening `/`: past the
/// closing `/` and the flags, or the line end.
fn regexp_end(line : StringView, start : Int32) -> Int32 {
  let n = line.length()
  let mut i = start + 1
  let mut class = false
  while i < n {
    match line[i] {
      '\\' => i += 2
      '[' => {
        class = true
        i += 1
      }
      ']' => {
        class = false
        i += 1
      }
      '/' if !class => {
        i += 1
        while i < n && is_word(line[i]) {
          i += 1
        }
        return i
      }
      _ => i += 1
    }
  }
  n
}

///|
/// Scan JavaScript from `start` for the brace that closes the action.
/// Returns where the code ends (the closing brace, or the line end) and the
/// action there; its depth is 0 when the action closed.
///
/// Strings, comments, regexp literals and template literals hide their
/// braces. A `${` in a template literal opens code whose closing `}`
/// returns to the template, so the depths at which that happens are a stack.
/// Whether a `/` starts a regexp depends on the token before it, which is
/// only known within the line: a line starts as if after an operator.
fn scan_action(
  line : StringView,
  start : Int32,
  open : Action,
) -> (Int32, Action) {
  let n = line.length()
  let mut i = start
  let mut depth = open.depth
  let mut lexical = open.lexical
  let mut templates = open.templates
  let mut regexp_allowed = true
  while i < n {
    let c = line[i]
    match lexical {
      BlockComment =>
        if c == '*' && i + 1 < n && line[i + 1] == '/' {
          lexical = Code
          i += 2
        } else {
          i += 1
        }
      Template =>
        if c == '\\' {
          i += 2
        } else if c == '$' && i + 1 < n && line[i + 1] == '{' {
          templates = templates.prepend(depth)
          depth += 1
          lexical = Code
          regexp_allowed = true
          i += 2
        } else {
          if c == '`' {
            lexical = Code
            regexp_allowed = false
          }
          i += 1
        }
      Code =>
        match c {
          ' ' | '\t' => i += 1
          '{' => {
            depth += 1
            regexp_allowed = true
            i += 1
          }
          '}' => {
            depth -= 1
            if templates is More(top, tail~) && top == depth {
              templates = tail
              lexical = Template
            } else if depth == 0 {
              return (
                i,
                { ..open, depth: 0, lexical: Code, templates: List([]), },
              )
            }
            regexp_allowed = false
            i += 1
          }
          '"' | '\'' => {
            // JavaScript strings end at the line end.
            let mut j = i + 1
            while j < n && line[j] != c {
              j += if line[j] == '\\' { 2 } else { 1 }
            }
            i = j + 1
            regexp_allowed = false
          }
          '`' => {
            lexical = Template
            i += 1
          }
          '/' if i + 1 < n && line[i + 1] == '/' => i = n
          '/' if i + 1 < n && line[i + 1] == '*' => {
            lexical = BlockComment
            i += 2
          }
          '/' if regexp_allowed => {
            i = regexp_end(line, i)
            regexp_allowed = false
          }
          _ if is_word(c) => {
            let mut j = i + 1
            while j < n && is_word(line[j]) {
              j += 1
            }
            regexp_allowed = regexp_after_word(line[i:j])
            i = j
          }
          ')' | ']' => {
            regexp_allowed = false
            i += 1
          }
          _ => {
            regexp_allowed = true
            i += 1
          }
        }
    }
  }
  (n, { ..open, depth, lexical, templates, })
}

///|
/// Color the action's code from `start` and return where the grammar
/// resumes, or the action still open at the line end.
fn action(
  line : StringView,
  start : Int32,
  open : Action,
  sink : @syntax.TokenSink,
  js : @syntax.Tokenizer?,
) -> (Int32, Action?) {
  let (end, scanned) = scan_action(line, start, open)
  let inner = match (js, open.inner) {
    (Some(js), Some(inner)) =>
      Some(sink.embed(start, js, line[start:end], inner))
    _ => {
      sink.push(start, end, string)
      None
    }
  }
  if scanned.depth == 0 {
    sink.push(end, end + 1, punctuation)
    (end + 1, None)
  } else {
    (end, Some({ ..scanned, inner, }))
  }
}

///|
/// A quoted literal or a character class from `start`, with its escapes
/// and an optional `i` (ignore case) suffix.
fn literal(
  line : StringView,
  start : Int32,
  close : UInt16,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let mut i = start + 1
  // A class's `[` is punctuation, pushed by the caller.
  let mut run = if close == ']' { start + 1 } else { start }
  while i < n {
    let c = line[i]
    if c == close {
      let end = if i + 1 < n && line[i + 1] == 'i' { i + 2 } else { i + 1 }
      if close == ']' {
        sink.push(run, i, tag)
        sink.push(i, i + 1, punctuation)
        sink.push(i + 1, end, tag)
      } else {
        sink.push(run, end, tag)
      }
      return end
    }
    if c == '\\' && i + 1 < n {
      sink.push(run, i, tag)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
      continue
    }
    i += 1
  }
  sink.push(run, n, tag)
  n
}

///|
/// Whether `line` is a Peggy import: `import { a as b } from "file"`.
fn imports(line : StringView) -> Bool {
  let start = skip_spaces(line, 0)
  line[start:] is ['i', 'm', 'p', 'o', 'r', 't', ' ' | '\t' | '{' | '*', ..]
}

///|
/// Whether a rule definition follows a name: `=`, maybe after a display
/// name string.
fn defines(line : StringView, from : Int32) -> Bool {
  let mut i = skip_spaces(line, from)
  if i < line.length() && line[i] is ('"' | '\'') {
    let quote = line[i]
    i += 1
    while i < line.length() && line[i] != quote {
      i += if line[i] == '\\' { 2 } else { 1 }
    }
    i = skip_spaces(line, i + 1)
  }
  i < line.length() && line[i] == '='
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
  js : () -> @syntax.Tokenizer?,
) -> State {
  let n = line.length()
  let mut i = 0
  if state.comment {
    match line.find("*/") {
      Some(end) => {
        sink.push(0, end + 2, comment)
        i = end + 2
      }
      None => {
        sink.push(0, n, comment)
        return state
      }
    }
  }
  if state.action is Some(open) {
    let (end, still) = action(line, 0, open, sink, js())
    if still is Some(_) {
      return { comment: false, action: still, }
    }
    i = end
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match line[i + 2:].find("*/") {
          Some(end) => {
            sink.push(i, i + 2 + end + 2, comment)
            i += 2 + end + 2
          }
          None => {
            sink.push(i, n, comment)
            return { comment: true, action: None, }
          }
        }
      '"' | '\'' => i = literal(line, i, c, string, sink)
      '[' => {
        sink.push(i, i + 1, punctuation)
        i = literal(line, i, ']', regexp, sink)
      }
      '{' => {
        sink.push(i, i + 1, punctuation)
        let tokenizer = js()
        let open = {
          depth: 1,
          lexical: Code,
          templates: List([]),
          inner: tokenizer.map(t => t.initial),
        }
        let (end, still) = action(line, i + 1, open, sink, tokenizer)
        if still is Some(_) {
          return { comment: false, action: still, }
        }
        i = end
      }
      'a'..<='z' | 'A'..<='Z' | '_' | '$' if c != '$' || is_word_at(line, i + 1) => {
        let mut j = i + 1
        while j < n && is_word(line[j]) {
          j += 1
        }
        let word = line[i:j]
        let tag = if j < n && line[j] == ':' {
          attribute
        } else if word is ("import" | "from" | "as") && imports(line) {
          keyword
        } else if defines(line, j) {
          variable.add(Declaration)
        } else {
          variable
        }
        sink.push(i, j, tag)
        i = j
      }
      '0'..<='9' => {
        let mut j = i
        while j < n && line[j] is ('0'..<='9') {
          j += 1
        }
        sink.push(i, j, number)
        i = j
      }
      '.' if line[i:] is ['.', '.', ..] => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '=' | '/' | '.' | '&' | '!' | '$' | '*' | '+' | '?' | '@' | '|' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      ':' | '(' | ')' | ';' | ',' | '}' | ']' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
  { comment: false, action: None, }
}
