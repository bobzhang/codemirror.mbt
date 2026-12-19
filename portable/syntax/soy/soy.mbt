///|
/// Soy (Closure Templates) as a `Mode[State]`: commands over HTML.
///
/// Commands `{if ...}`, `{/if}` and print tags `{$x |escapeHtml}`,
/// `{literal}` blocks, whose content is not parsed, and comments `/* */`
/// and `//` (at the start of a line or after white space). The names a
/// command declares, its attributes, parameter types and template names
/// are typed. A `kind` attribute on `template`, `deltemplate`, `element`,
/// `let` or `param` switches the content up to the matching end tag to
/// `css`, `js` (`javascript`) or plain text (`text`, `uri`, `attributes`
/// and the rest).
///
/// HTML content is highlighted as `htmlmixed`, or `html` when `resolve`
/// has no `htmlmixed`, and left plain when it has neither, as are the
/// other kinds without a language. Each language's own state lives in
/// `State`, so equal states still mean the rest of the document tokenizes
/// the same way.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let bases = Bases::{
    html: @template.Base::html(resolve),
    css: @template.Base::new(resolve, ["css"]),
    js: @template.Base::new(resolve, ["javascript", "js"]),
  }
  @syntax.Mode::new(
    "soy",
    initial={ kind: Html, base: None, frames: @list.List([]), at: Text, },
    tokenize_line=(line, state, sink) => {
      let run = Run::{
        text: line,
        sink,
        bases,
        pos: 0,
        kind: state.kind,
        base: state.base,
        frames: state.frames,
        at: state.at,
      }
      run.run()
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// The language of the content.
  kind : Kind
  /// Its state; `None` is its initial state.
  base : @syntax.TokenizerState?
  /// The commands that switched the content's kind and are still open,
  /// innermost first.
  frames : @list.List[Frame]
  at : At
}

///|
/// The language of a template's content.
#derive(Eq, Hash, Debug)
priv enum Kind {
  Html
  Css
  Js
  Plain
}

///|
/// An open command that switched the kind: its name, and the kind and
/// state to go back to at its end tag.
#derive(Eq, Hash, Debug)
priv struct Frame {
  tag : String
  kind : Kind
  base : @syntax.TokenizerState?
}

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
priv enum At {
  /// In the content.
  Text
  /// Inside `/* ... */` in the content.
  Comment
  /// Inside a `{literal}` block.
  Literal
  /// Inside a command.
  Tag(Command)
}

///|
#derive(Eq, Hash, Debug)
priv struct Command {
  /// The command's name, with a leading `/` for an end tag, or `print`.
  name : String
  /// The quote of the open string, or 0.
  quote : UInt16
  /// What the next name is.
  expect : Expect
  /// After the `:` of a parameter declaration: names are types.
  types : Bool
  /// What the next word follows: `.` for a field, `|` for a print
  /// directive, or 0.
  after : UInt16
  /// The kind its `kind` attribute gives the content, if any.
  switch : Kind?
}

///|
#derive(Eq, Hash, Debug)
priv enum Expect {
  Nothing
  /// A template's name, declared: `{template .name}`.
  TemplateName
  /// A namespace: `{namespace a.b}`.
  Namespace
  /// A parameter's name, declared: `{@param name: type}`.
  ParamName
  /// A variable, declared: `{let $x}`, `{for $i in ...}`.
  VariableName
  /// A template called: `{call .name}`.
  Callee
  /// A parameter passed: `{param name: ...}`.
  ParamRef
}

///|
priv struct Bases {
  html : @template.Base
  css : @template.Base
  js : @template.Base
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let definition : @syntax.Tag = @syntax.Tag::new(Variable).add(Declaration)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
priv struct Run {
  text : StringView
  sink : @syntax.TokenSink
  bases : Bases
  mut pos : Int32
  mut kind : Kind
  mut base : @syntax.TokenizerState?
  mut frames : @list.List[Frame]
  mut at : At
}

///|
fn Run::run(self : Run) -> State {
  let len = self.text.length()
  while true {
    match self.at {
      Text => self.text_part()
      Comment => self.comment_part()
      Literal => self.literal_part()
      Tag(command) => self.command_part(command)
    }
    if self.pos >= len {
      break
    }
  }
  { kind: self.kind, base: self.base, frames: self.frames, at: self.at, }
}

///|
/// Run the content's language over `[start, end)`. An empty stretch is
/// skipped unless it is the whole line, so the language sees every line
/// that is all content, blank ones included.
fn Run::embed(self : Run, start : Int32, end : Int32) -> Unit {
  if end > start || self.text.length() == 0 {
    let base = match self.kind {
      Html => self.bases.html
      Css => self.bases.css
      Js => self.bases.js
      Plain => return
    }
    self.base = base.embed(self.sink, self.text, start, end, self.base)
  }
}

///|
fn Run::at(self : Run, pos : Int32, s : String) -> Bool {
  self.text[pos:].has_prefix(s)
}

///|
fn Run::char_at(self : Run, pos : Int32) -> UInt16 {
  if pos >= 0 && pos < self.text.length() {
    self.text[pos]
  } else {
    0
  }
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\n' | '\u{c}')
}

///|
fn is_word_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn is_word(c : UInt16) -> Bool {
  is_word_start(c) || c is ('0'..<='9')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Run::word_end(self : Run, from : Int32) -> Int32 {
  let text = self.text
  let mut j = from
  while j < text.length() && is_word(text[j]) {
    j += 1
  }
  j
}

///|
/// A `//` comment starts at `i`: at the start of the line or after white
/// space, so `http://` stays text.
fn Run::line_comment_at(self : Run, i : Int32) -> Bool {
  self.at(i, "//") && (i == 0 || is_space(self.text[i - 1]))
}

///|
fn Run::text_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  let mut i = start
  while i < len {
    if text[i] == '{' || self.at(i, "/*") || self.line_comment_at(i) {
      break
    }
    i += 1
  }
  self.embed(start, i)
  if i >= len {
    self.pos = len
    return
  }
  if self.at(i, "//") {
    self.sink.push(i, len, comment)
    self.pos = len
    return
  }
  if self.at(i, "/*") {
    self.sink.push(i, i + 2, comment)
    self.pos = i + 2
    self.at = Comment
    return
  }
  if self.at(i, "{literal}") {
    self.sink.push(i, i + 9, keyword)
    self.pos = i + 9
    self.at = Literal
    return
  }
  // A command: `{name`, `{/name`, `{@param`, `{\n}`, followed by white
  // space, the end of the line, `}`, `/}` or a comment.
  let mut begin = i + 1
  if self.char_at(begin) is ('/' | '@' | '\\') {
    begin += 1
  }
  let word = self.word_end(begin)
  let mut end = word
  if self.char_at(end) == '?' {
    end += 1
  }
  let after = self.char_at(end)
  let command = word > begin &&
    (
      end == len ||
      is_space(after) ||
      after == '}' ||
      self.at(end, "/}") ||
      self.at(end, "//") ||
      self.at(end, "/*")
    )
  let name = if command { text[i + 1:end].to_owned() } else { "print" }
  let tag_end = if command { end } else { i + 1 }
  self.sink.push(i, tag_end, keyword)
  self.pos = tag_end
  let expect = match name {
    "template" | "deltemplate" | "element" | "const" => TemplateName
    "namespace" => Namespace
    "@param"
    | "@param?"
    | "@inject"
    | "@inject?"
    | "@state"
    | "@attribute"
    | "@attribute?"
    | "extern" => ParamName
    "let" | "for" | "foreach" => VariableName
    "call" | "delcall" => Callee
    "param" => ParamRef
    _ => Nothing
  }
  self.at = Tag({
    name,
    quote: 0,
    expect,
    types: false,
    after: 0,
    switch: None,
  })
}

///|
fn Run::comment_part(self : Run) -> Unit {
  let text = self.text
  let start = self.pos
  match text[start:].find("*/") {
    Some(offset) => {
      self.sink.push(start, start + offset + 2, comment)
      self.pos = start + offset + 2
      self.at = Text
    }
    None => {
      self.sink.push(start, text.length(), comment)
      self.pos = text.length()
    }
  }
}

///|
fn Run::literal_part(self : Run) -> Unit {
  let text = self.text
  let start = self.pos
  let end = match text[start:].find("{/literal}") {
    Some(offset) => start + offset
    None => text.length()
  }
  self.embed(start, end)
  self.pos = end
  if end < text.length() {
    self.at = Text
  }
}

///|
/// The kind a `kind` attribute's value names.
fn kind_of(value : StringView) -> Kind {
  match value {
    "html" => Html
    "css" => Css
    "js" | "javascript" => Js
    _ => Plain
  }
}

///|
/// A command closes: an end tag ends the frame it matches, and a start
/// tag with a `kind` opens one.
fn Run::close(self : Run, command : Command, self_closing : Bool) -> Unit {
  if command.name.has_prefix("/") {
    if self.frames is More(frame, tail~) && "/" + frame.tag == command.name {
      self.kind = frame.kind
      self.base = frame.base
      self.frames = tail
    }
  } else if command.switch is Some(kind) && !self_closing {
    self.frames = self.frames.prepend({
      tag: command.name,
      kind: self.kind,
      base: self.base,
    })
    self.kind = kind
    self.base = None
  }
  self.at = Text
}

///|
fn Run::command_part(self : Run, command : Command) -> Unit {
  let text = self.text
  let len = text.length()
  let mut quote = command.quote
  let mut expect = command.expect
  let mut types = command.types
  let mut after = command.after
  let mut switch = command.switch
  let mut kind_value = false
  while self.pos < len {
    let pos = self.pos
    let c = text[pos]
    if quote != 0 {
      let mut j = pos
      while j < len {
        if text[j] == '\\' {
          j = (j + 2).min(len)
        } else if text[j] == quote {
          j += 1
          quote = 0
          break
        } else {
          j += 1
        }
      }
      if kind_value && quote == 0 && j - 1 > pos {
        switch = Some(kind_of(text[pos:j - 1]))
      }
      kind_value = false
      self.sink.push(pos, j, string)
      self.pos = j
      continue
    }
    if c == '}' || self.at(pos, "/}") {
      let end = if c == '}' { pos + 1 } else { pos + 2 }
      self.sink.push(pos, end, keyword)
      self.pos = end
      self.close({ ..command, switch, }, c != '}')
      return
    }
    if self.at(pos, "/*") {
      let end = match text[pos + 2:].find("*/") {
        Some(offset) => pos + 2 + offset + 2
        None => len
      }
      self.sink.push(pos, end, comment)
      self.pos = end
      continue
    }
    if self.line_comment_at(pos) {
      self.sink.push(pos, len, comment)
      self.pos = len
      continue
    }
    if is_space(c) {
      self.pos = pos + 1
      continue
    }
    let follows = after
    after = 0
    let expected = expect
    expect = Nothing
    if c == '$' && is_word_start(self.char_at(pos + 1)) {
      let end = self.word_end(pos + 1)
      let token = if expected is VariableName { definition } else { variable }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    if (is_word_start(c) || (c == '.' && is_word_start(self.char_at(pos + 1)))) &&
      expected is (TemplateName | Namespace | Callee) {
      // A dotted name: `.hello`, `demo.templates`, `ns.other`.
      let mut end = if c == '.' { pos + 1 } else { pos }
      while true {
        end = self.word_end(end)
        if self.char_at(end) == '.' && is_word_start(self.char_at(end + 1)) {
          end += 1
        } else {
          break
        }
      }
      let token = if expected is TemplateName { definition } else { variable }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    if is_digit(c) {
      let mut j = pos + 1
      if c == '0' && self.char_at(j) is ('x' | 'X') {
        j += 1
        while self.char_at(j) is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
          j += 1
        }
      } else {
        while is_digit(self.char_at(j)) {
          j += 1
        }
        if self.char_at(j) == '.' && is_digit(self.char_at(j + 1)) {
          j += 1
          while is_digit(self.char_at(j)) {
            j += 1
          }
        }
        if self.char_at(j) is ('e' | 'E') {
          let mut k = j + 1
          if self.char_at(k) is ('+' | '-') {
            k += 1
          }
          if is_digit(self.char_at(k)) {
            j = k
            while is_digit(self.char_at(j)) {
              j += 1
            }
          }
        }
      }
      self.sink.push(pos, j, number)
      self.pos = j
      continue
    }
    if is_word_start(c) {
      let end = self.word_end(pos)
      let word = text[pos:end]
      let token = if expected is ParamName {
        definition
      } else if expected is ParamRef {
        property
      } else if follows == '.' {
        property
      } else if follows == '|' {
        function
      } else if self.char_at(end) == '=' && self.char_at(end + 1) != '=' {
        kind_value = word == "kind" &&
          command.name
          is ("template" | "deltemplate" | "element" | "let" | "param")
        attribute
      } else if word is ("and" | "or" | "not" | "in" | "as" | "if" | "for") {
        keyword
      } else if word is ("true" | "false" | "null") {
        atom
      } else if word is ("map" | "record") && self.char_at(end) == '(' {
        keyword
      } else if types {
        type_
      } else if self.char_at(end) == '(' {
        function
      } else {
        variable
      }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    let token = match c {
      '"' | '\'' => {
        quote = c
        Some(string)
      }
      '|' => {
        after = '|'
        Some(operator)
      }
      '.' => {
        after = '.'
        Some(punctuation)
      }
      ':' => {
        if command.name.has_prefix("@") || command.name == "extern" {
          types = true
        }
        Some(punctuation)
      }
      '=' => {
        // The value after a parameter's type is an expression.
        types = false
        Some(operator)
      }
      '+' | '-' | '*' | '/' | '%' | '<' | '>' | '!' | '?' => Some(operator)
      '(' | ')' | '[' | ']' | ',' | '{' | ';' => Some(punctuation)
      _ => None
    }
    if token is Some(token) {
      self.sink.push(pos, pos + 1, token)
    }
    self.pos = pos + 1
  }
  self.at = Tag({ ..command, quote, expect, types, after, switch, })
}
