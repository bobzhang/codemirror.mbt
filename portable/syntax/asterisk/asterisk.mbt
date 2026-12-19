///|
/// Asterisk dialplans (`extensions.conf`) as a `Mode[State]`.
///
/// A line is a `[context]` header, a `#include` or `#exec` directive, or a
/// `name => value` statement. `exten => 100,1,Dial(...)` and `same =>
/// n,Dial(...)` split their value into an extension, a priority and an
/// application call. Only a `;-- ... --;` block comment survives a line
/// end, so that is the whole of the state.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("asterisk", initial=Code, tokenize_line~)
}

///|
/// The Asterisk mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `;-- ... --;` block comment.
  Comment
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
}

///|
/// The end of the block comment that continues at `at`, or `None` when it
/// runs past the line.
fn Line::block_comment(self : Line, at : Int32) -> Int32? {
  let text = self.text
  let end = match text[at:].find("--;") {
    Some(i) => Some(at + i + 3)
    None => None
  }
  self.sink.push(at, end.unwrap_or(text.length()), comment)
  end
}

///|
/// A comment at `at`, which `text[at]` is `;` for. Returns the state after
/// it: `;--` not followed by another `-` opens a block comment. A block
/// comment that closes on the line resumes a value, or a whole line when
/// the comment began it.
fn Line::comment(self : Line, at : Int32, line_start~ : Bool = false) -> State {
  let rest = self.text[at:]
  if rest is [';', '-', '-', .. tail] && !(tail is ['-', ..]) {
    self.sink.push(at, at + 3, comment)
    match self.block_comment(at + 3) {
      Some(end) if line_start => self.line(end)
      Some(end) => self.value(end)
      None => Comment
    }
  } else {
    self.sink.push(at, self.text.length(), comment)
    Code
  }
}

///|
fn skip_spaces(text : StringView, at : Int32) -> Int32 {
  let mut at = at
  while at < text.length() && text[at] is (' ' | '\t') {
    at += 1
  }
  at
}

///|
/// The end of a field at `at`: the next `,`, the start of a comment, or
/// the end of the line.
fn field_end(text : StringView, at : Int32) -> Int32 {
  let mut end = at
  while end < text.length() && !(text[end] is (',' | ';')) {
    end += 1
  }
  // Trailing spaces belong to no token.
  while end > at && text[end - 1] is (' ' | '\t') {
    end -= 1
  }
  end
}

///|
/// The end of `${...}` at `at`, counting nested braces.
fn reference_end(text : StringView, at : Int32) -> Int32 {
  let mut depth = 0
  let mut end = at + 1
  while end < text.length() {
    match text[end] {
      '{' => depth += 1
      '}' => {
        depth -= 1
        if depth == 0 {
          return end + 1
        }
      }
      _ => ()
    }
    end += 1
  }
  end
}

///|
/// Whether `text[at:end]` is a whole argument: nothing but separators
/// around it.
fn standalone(text : StringView, at : Int32, end : Int32) -> Bool {
  (at == 0 || text[at - 1] is (',' | '(' | ' ' | '\t' | '=' | '>')) &&
  (end == text.length() || text[end] is (',' | ')' | ' ' | '\t' | ';'))
}

///|
/// Tokenize a value from `at` to the end of the line: variable references,
/// `$[...]` expressions, quoted strings, escapes, separators and numbers.
fn Line::value(self : Line, at : Int32) -> State {
  let text = self.text
  // How many `$[` expressions are open: operators only count inside one.
  let mut depth = 0
  for at = at, view = text[at:] {
    lexmatch view {
      re"^$" => break Code
      (re"^;", after=_) => break self.comment(at)
      (re"^\\." as s, after=rest) => {
        self.sink.push(at, at + s.length(), escape)
        continue at + s.length(), rest
      }
      (re"^\$[{]", after=_) => {
        let end = reference_end(text, at)
        self.sink.push(at, end, variable)
        continue end, text[end:]
      }
      (re"^\$\[", after=rest) => {
        self.sink.push(at, at + 2, punctuation)
        depth += 1
        continue at + 2, rest
      }
      (re"^\]", after=rest) => {
        if depth > 0 {
          self.sink.push(at, at + 1, punctuation)
          depth -= 1
        }
        continue at + 1, rest
      }
      (re"^[=<>!&|+\-*/%?:~]+" as s, after=rest) => {
        let end = at + s.length()
        if depth > 0 {
          self.sink.push(at, end, operator)
        } else if s == "|" {
          self.sink.push(at, end, punctuation)
        }
        continue end, rest
      }
      (re"^\"(?:[^\"\\]|\\.)*\"?" as s, after=rest) => {
        let end = at + s.length()
        self.sink.push(at, end, string)
        continue end, rest
      }
      (re"^[(),]", after=rest) => {
        self.sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^[0-9]+" as s, after=rest) => {
        let end = at + s.length()
        if standalone(text, at, end) {
          self.sink.push(at, end, number)
        }
        continue end, rest
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_]*|^." as s, after=rest) =>
        continue at + s.length(), rest
    }
  }
}

///|
/// The priority field of `exten` and `same`: a number, `n`, `s` or
/// `hint`, with an optional `(label)`.
fn Line::priority(self : Line, at : Int32, end : Int32) -> Unit {
  let text = self.text
  let mut name_end = at
  while name_end < end && text[name_end] != '(' {
    name_end += 1
  }
  let name = text[at:name_end]
  lexmatch name {
    re"^[0-9]+$" => self.sink.push(at, name_end, number)
    re"^(?:n|s|hint)$" => self.sink.push(at, name_end, constant)
    _ => ()
  }
  if name_end < end {
    let close = if text[end - 1] == ')' { end - 1 } else { end }
    self.sink.push(name_end, name_end + 1, punctuation)
    self.sink.push(name_end + 1, close, declaration)
    self.sink.push(close, end, punctuation)
  }
}

///|
/// The application field: `Name(arguments)`.
fn Line::application(self : Line, at : Int32) -> State {
  let text = self.text
  let mut end = at
  while end < text.length() &&
        text[end] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
    end += 1
  }
  let name = text[at:end].to_owned().to_lower()
  self.sink.push(
    at,
    end,
    if apps.contains(name) {
      function.add(Builtin)
    } else {
      function
    },
  )
  self.value(end)
}

///|
/// A comma at `at`, if there is one, and where the next field starts.
fn Line::comma(self : Line, at : Int32) -> Int32? {
  let at = skip_spaces(self.text, at)
  guard at < self.text.length() && self.text[at] == ',' else { return None }
  self.sink.push(at, at + 1, punctuation)
  Some(skip_spaces(self.text, at + 1))
}

///|
/// A statement's value after `=>`, by the statement's keyword.
fn Line::statement(self : Line, name : StringView, at : Int32) -> State {
  let text = self.text
  match name {
    "exten" => {
      let end = field_end(text, at)
      self.sink.push(at, end, declaration)
      guard self.comma(end) is Some(at) else { return self.value(end) }
      self.same(at)
    }
    "same" => self.same(at)
    "include" | "ignorepat" | "switch" => {
      let end = field_end(text, at)
      self.sink.push(at, end, variable)
      self.value(end)
    }
    _ => self.value(at)
  }
}

///|
/// A priority, then an application.
fn Line::same(self : Line, at : Int32) -> State {
  let end = field_end(self.text, at)
  self.priority(at, end)
  guard self.comma(end) is Some(at) else { return self.value(end) }
  self.application(at)
}

///|
fn tokenize_line(
  text : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let line = Line::{ text, sink, }
  match state {
    Comment =>
      match line.block_comment(0) {
        Some(end) => line.line(end)
        None => Comment
      }
    Code => line.line(0)
  }
}

///|
/// A line from `start`, after any block comment that ends on it.
fn Line::line(self : Line, start : Int32) -> State {
  let line = self
  let text = self.text
  let sink = self.sink
  let at = skip_spaces(text, start)
  lexmatch text[at:] {
    re"^$" => Code
    (re"^;", after=_) => line.comment(at, line_start=true)
    (re"^\[[^\]]*\]?" as s, after=_) => {
      // `[name]`, optionally followed by `(!)` or `(template)`.
      let end = at + s.length()
      sink.push(at, end, heading)
      line.value(end)
    }
    (re"^#(?:include|exec)" as s, after=rest) => {
      let end = at + s.length()
      sink.push(at, end, meta)
      let from = skip_spaces(text, end)
      let stop = field_end(text, from)
      sink.push(from, stop, string)
      ignore(rest)
      line.value(stop)
    }
    (re"^[a-zA-Z_][a-zA-Z0-9_\-]*" as name, after=rest) => {
      let end = at + name.length()
      let op = skip_spaces(text, end)
      lexmatch text[op:] {
        (re"^=>?" as arrow, after=_) => {
          let tag = match name {
            "exten" | "same" | "include" | "ignorepat" | "switch" => keyword
            _ => property
          }
          sink.push(at, end, tag)
          let after = op + arrow.length()
          sink.push(op, after, operator)
          line.statement(name, skip_spaces(text, after))
        }
        _ => {
          ignore(rest)
          line.value(end)
        }
      }
    }
    _ => line.value(at)
  }
}
