///|
/// Slim as a `Mode[State]`, following CodeMirror's `slim` mode.
///
/// A line starts with a tag (`p`, `#id`, `.class`, attributes `a="x"` or
/// in `(...)`, `[...]` or `{...}`), `|` or `'` text, `<` HTML, `/` a
/// comment, `-`, `=` or `==` Ruby, `doctype`, or a filter such as
/// `javascript:`. After a tag come its text (HTML), `=` Ruby, or `:` and
/// another tag. Text, comments and filters continue on the lines indented
/// under them. Attribute values are strings or Ruby, `#{...}` in text and
/// strings is Ruby, and Ruby lines continue after a trailing `\` or `,`.
///
/// `resolve` finds `ruby`, the filters' languages and `htmlmixed`'s
/// JavaScript and CSS by name when they are first needed; without them
/// those parts are plain.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let html = @htmlmixed.mode(resolve~).tokenizer()
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new(
    "slim",
    initial={
      html: html.initial,
      ruby: None,
      line: Slim,
      stack: @list.List([]),
    },
    // A filter's language may read one line ahead, as Markdown does.
    lookahead=1,
    tokenize_line=(text, state, sink) => {
      let line = Line::{
        text,
        sink,
        html,
        languages,
        indented: @syntax.leading_whitespace(text).0,
        pos: 0,
        start_of_line: true,
        state,
      }
      line.run()
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// The HTML's state, shared by every piece of text.
  html : @syntax.TokenizerState
  /// Ruby's state, shared by Ruby lines and interpolations as in
  /// CodeMirror (attribute values start afresh); `None` when initial.
  ruby : @syntax.TokenizerState?
  /// How the next line starts.
  line : Kind
  /// The blocks open, innermost first.
  stack : @list.List[Frame]
}

///|
/// How a line starts.
#derive(Eq, Hash, Debug)
priv enum Kind {
  /// A Slim line.
  Slim
  /// Text, as HTML.
  Text
  Comment
  /// The first line of a filter's block, which fixes its indentation.
  FirstSub
  /// A line of a filter's block.
  Sub
  /// Inside attributes in brackets.
  Wrapper
  /// Ruby continued from a `-` or `=` line at `column`.
  Code(column~ : Int32)
  /// A quoted attribute value continued by a `\` at the end of the line
  /// before, in brackets when `wrapper`.
  Quoted(quote~ : UInt16, wrapper~ : Bool)
}

///|
/// An open block, which ends at the first line indented less than
/// `indented`, where `after` (or `line`) starts lines again.
#derive(Eq, Hash, Debug)
priv enum Frame {
  Block(indented~ : Int32, after~ : Kind)
  /// A filter's block in the language at index `language` (-1 for none),
  /// in state `inner` (`None` before its first line).
  Filter(
    indented~ : Int32,
    after~ : Kind,
    language~ : Int32,
    inner~ : @syntax.TokenizerState?,
  )
  /// Attributes in brackets, up to `close`.
  Brackets(indented~ : Int32, close~ : UInt16, line~ : Kind)
  /// A Ruby line or a quoted value continued once.
  Continuation(indented~ : Int32, after~ : Kind)
}

///|
fn Frame::indented(self : Frame) -> Int32 {
  match self {
    Block(indented~, ..)
    | Filter(indented~, ..)
    | Brackets(indented~, ..)
    | Continuation(indented~, ..) => indented
  }
}

///|
fn Frame::after(self : Frame) -> Kind {
  match self {
    Block(after~, ..) | Filter(after~, ..) | Continuation(after~, ..) => after
    Brackets(line~, ..) => line
  }
}

///|
/// Languages resolved so far, memoized per exact name.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
/// Names that resolve to nothing are not remembered.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  guard (self.resolve)(name) is Some(tokenizer) else { return -1 }
  self.tokenizers.push(tokenizer)
  let index = self.tokenizers.length() - 1
  self.names[name] = index
  index
}

///|
/// The language of each filter, by its name in the registry, or `None`
/// for those without one.
let filters : @syntax.WordMap[String?] = @syntax.WordMap::new([
  (["ruby"], Some("ruby")),
  (["javascript"], Some("javascript")),
  (["css"], Some("css")),
  (["sass"], Some("sass")),
  (["scss"], Some("scss")),
  (["less"], Some("less")),
  (["styl"], Some("stylus")),
  (["coffee"], Some("coffeescript")),
  (["markdown"], Some("markdown")),
  (["textile"], Some("textile")),
  (["erb"], Some("erb")),
  (
    ["asciidoc", "creole", "wiki", "mediawiki", "rdoc", "builder", "nokogiri"],
    None,
  ),
])

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
/// What reads the next token on a line.
priv enum Step {
  /// At the start of a Slim line, or a tag.
  Start
  TagExtras
  Classes
  Attributes
  Assign
  Value
  Content
  /// Ruby to the end of the line.
  RubyRest
  /// A `-` or `=` line's Ruby, which may continue on the next line.
  RubyLine(Int32)
  /// Text to the end of the line.
  Html
  /// `<` HTML to the end of the line.
  HtmlLine
  CommentRest
  /// Inside attributes in brackets.
  InBrackets
  BracketAssign
  BracketValue
  SubRest
  /// The rest of a quoted value from the line before, then `next`.
  QuotedRest(UInt16, Step)
  /// The rest of the line is plain.
  Plain
}

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  html : @syntax.Tokenizer
  languages : Languages
  indented : Int32
  mut pos : Int32
  mut start_of_line : Bool
  mut state : State
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// CodeMirror's XML name start characters. Surrogates are not among them,
/// so a name never ends between the two halves of a character.
fn is_name_start(c : UInt16) -> Bool {
  c
  is ('a'..<='z'
  | 'A'..<='Z'
  | '_'
  | 0xc0..<=0xd6
  | 0xd8..<=0xf6
  | 0xf8..<=0x2ff
  | 0x370..<=0x37d
  | 0x37f..<=0x1fff
  | 0x200c..<=0x200d
  | 0x2070..<=0x218f
  | 0x2c00..<=0x2fef
  | 0x3001..<=0xd7ff
  | 0xf900..<=0xfdcf
  | 0xfdf0..<=0xfffd)
}

///|
fn is_name(c : UInt16) -> Bool {
  is_name_start(c) ||
  c is ('-' | '0'..<='9' | 0xb7 | 0x300..<=0x36f | 0x203f..<=0x2040)
}

///|
/// The column of offset `at`, with tabs of four as `leading_whitespace`
/// counts them.
fn column_at(text : StringView, at : Int32) -> Int32 {
  let mut column = 0
  for i in 0..<at {
    column += if text[i] == '\t' { 4 - column % 4 } else { 1 }
  }
  column
}

///|
fn Line::run_of(self : Line, from : Int32, ok : (UInt16) -> Bool) -> Int32 {
  let mut end = from
  while end < self.text.length() && ok(self.text[end]) {
    end += 1
  }
  end
}

///|
fn Line::set_line(self : Line, line : Kind) -> Unit {
  self.state = { ..self.state, line, }
}

///|
fn Line::push_frame(self : Line, frame : Frame) -> Unit {
  self.state = { ..self.state, stack: self.state.stack.prepend(frame), }
}

///|
fn Line::pop_frame(self : Line) -> Frame? {
  guard self.state.stack is More(top, tail~) else { return None }
  self.state = { ..self.state, stack: tail, }
  Some(top)
}

///|
fn Line::run(self : Line) -> State {
  let n = self.text.length()
  if n == 0 {
    // A blank line belongs to an open filter, whose language sees it.
    if self.state.line is Sub {
      self.filter_segment(0)
    }
    return self.state
  }
  while self.state.line != FirstSub &&
        self.state.stack is More(top, ..) &&
        top.indented() > self.indented {
    ignore(self.pop_frame())
    self.set_line(top.after())
  }
  let mut step = match self.state.line {
    Slim => Start
    Text => Html
    Comment => CommentRest
    FirstSub => {
      if self.pop_frame() is Some(Filter(after~, language~, inner~, ..)) {
        self.push_frame(
          Filter(indented=self.indented, after~, language~, inner~),
        )
      }
      self.set_line(Sub)
      SubRest
    }
    Sub => SubRest
    Wrapper => InBrackets
    Code(column~) => {
      // The continuation lasts one line.
      if self.state.stack is More(Continuation(after~, ..), ..) {
        ignore(self.pop_frame())
        self.set_line(after)
      }
      RubyLine(column)
    }
    Quoted(quote~, wrapper~) => {
      if self.state.stack is More(Continuation(after~, ..), ..) {
        ignore(self.pop_frame())
        self.set_line(after)
      }
      QuotedRest(quote, if wrapper { InBrackets } else { Attributes })
    }
  }
  while self.pos < n {
    if is_space(self.text[self.pos]) {
      self.pos = self.run_of(self.pos, is_space)
      continue
    }
    step = self.step(step)
    self.start_of_line = false
  }
  self.state
}

///|
/// Read one token, and return what reads the next.
fn Line::step(self : Line, step : Step) -> Step {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  match step {
    Start => if self.start_of_line { self.start_line() } else { self.tag() }
    TagExtras =>
      if text[pos:] is ['<' | '>', ..] {
        let end = if pos + 1 < n &&
          text[pos + 1] is ('<' | '>') &&
          text[pos + 1] != text[pos] {
          pos + 2
        } else {
          pos + 1
        }
        self.pos = end
        Classes
      } else {
        self.classes()
      }
    Classes => self.classes()
    Attributes => self.attributes()
    Assign => {
      self.pos = if text[pos:].has_prefix("==") { pos + 2 } else { pos + 1 }
      Value
    }
    Value => self.value(Attributes)
    Content => self.content()
    RubyRest => {
      self.ruby(n)
      RubyRest
    }
    RubyLine(column) => {
      // A trailing unescaped `\` continues the line, as does a trailing `,`.
      let mut last = n - 1
      while last >= pos && is_space(text[last]) {
        last -= 1
      }
      let mut slashes = 0
      while last - slashes >= pos && text[last - slashes] == '\\' {
        slashes += 1
      }
      let end = if slashes % 2 == 1 { last } else { n }
      self.ruby(end)
      if slashes % 2 == 1 || (last >= pos && text[last] == ',') {
        self.push_frame(Continuation(indented=column, after=self.state.line))
        self.set_line(Code(column~))
      }
      self.pos = n
      RubyLine(column)
    }
    Html => {
      self.text_run(n)
      Html
    }
    HtmlLine => {
      let end = if text[n - 1] == '\\' { n - 1 } else { n }
      self.text_run(end)
      self.pos = n
      HtmlLine
    }
    CommentRest => {
      self.sink.push(pos, n, comment)
      self.pos = n
      CommentRest
    }
    InBrackets => self.in_brackets()
    BracketAssign =>
      if text[pos] == '=' {
        self.pos = if text[pos:].has_prefix("==") { pos + 2 } else { pos + 1 }
        BracketValue
      } else {
        self.in_brackets()
      }
    BracketValue => self.value(InBrackets)
    SubRest => {
      self.filter_segment(pos)
      SubRest
    }
    QuotedRest(quote, next) => {
      self.quoted(quote, next, opened=true)
      next
    }
    Plain => {
      self.pos = n
      Plain
    }
  }
}

///|
fn Line::start_line(self : Line) -> Step {
  let text = self.text
  let pos = self.pos
  let c = text[pos]
  if c == '<' {
    return self.step(HtmlLine)
  }
  if c is ('|' | '\'') {
    self.pos = pos + 1
    return self.open_text(pos + 1)
  }
  if c == '/' {
    self.push_frame(Block(indented=self.indented + 1, after=self.state.line))
    self.set_line(Comment)
    return self.step(CommentRest)
  }
  if c == '-' || c == '=' {
    let mut end = pos + 1
    if c == '=' {
      if end < text.length() && text[end] == '=' {
        end += 1
      }
      if end < text.length() && text[end] is ('<' | '>') {
        end += 1
      }
    }
    self.sink.push(pos, end, operator)
    self.pos = end
    return RubyLine(column_at(text, pos))
  }
  if text[pos:].has_prefix("doctype") &&
    (pos + 7 >= text.length() || !is_word(text[pos + 7])) {
    self.sink.push(pos, pos + 7, keyword)
    self.pos = pos + 7
    return Plain
  }
  let name_end = self.run_of(pos, is_word)
  if name_end < text.length() &&
    text[name_end] == ':' &&
    filters.get(text[pos:name_end]) is Some(name) {
    self.sink.push(pos, name_end + 1, keyword)
    self.pos = name_end + 1
    let language = match name {
      Some(name) => self.languages.index(name)
      None => -1
    }
    let content = self.run_of(name_end + 1, is_space)
    if content < text.length() {
      // Text after the name is the filter's first line, and its column the
      // filter's indentation, as in CodeMirror: a line indented less ends
      // the filter.
      self.push_frame(
        Filter(
          indented=column_at(text, content),
          after=self.state.line,
          language~,
          inner=None,
        ),
      )
      self.set_line(Sub)
      self.filter_segment(content, first=true)
      return Plain
    }
    self.push_frame(
      Filter(
        indented=self.indented + 1,
        after=self.state.line,
        language~,
        inner=None,
      ),
    )
    self.set_line(FirstSub)
    return Plain
  }
  self.tag()
}

///|
/// Text from `at`: the rest of the line and the lines indented past `at`.
fn Line::open_text(self : Line, at : Int32) -> Step {
  let column = column_at(self.text, at)
  self.push_frame(Block(indented=column, after=self.state.line))
  self.set_line(Text)
  Html
}

///|
fn Line::tag(self : Line) -> Step {
  let text = self.text
  let pos = self.pos
  if text[pos] == '*' {
    self.pos = pos + 1
    self.splat(None)
    return TagExtras
  }
  if text[pos] == ':' || is_name_start(text[pos]) {
    let end = if pos + 2 < text.length() &&
      text[pos + 1] == ':' &&
      is_name(text[pos + 2]) {
      pos + 3
    } else {
      self.run_of(pos + 1, is_name)
    }
    self.sink.push(pos, end, tag)
    self.pos = end
    return TagExtras
  }
  self.classes()
}

///|
/// `#id` or `.class`, then attributes.
fn Line::classes(self : Line) -> Step {
  let text = self.text
  let pos = self.pos
  let n = text.length()
  let c = text[pos]
  if c == '#' || c == '.' {
    let mut start = pos + 1
    if c == '.' && start < n && text[start] == '-' {
      start += 1
    }
    let letters = self.run_of(start, c => c is ('a'..<='z' | 'A'..<='Z' | '_'))
    if letters > start {
      let end = self.run_of(letters, c => is_word(c) || c == '-')
      self.sink.push(pos, end, attribute)
      self.pos = end
      return Classes
    }
  }
  self.attributes()
}

///|
fn Line::attributes(self : Line) -> Step {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  let c = text[pos]
  if c is ('[' | '{' | '(') {
    let close : UInt16 = match c {
      '[' => ']'
      '{' => '}'
      _ => ')'
    }
    self.push_frame(
      Brackets(indented=self.indented + 1, close~, line=self.state.line),
    )
    self.set_line(Wrapper)
    self.pos = pos + 1
    return InBrackets
  }
  if c == ':' || is_name_start(c) {
    let end = self.run_of(pos + 1, c => is_name(c) || c is (':' | '.'))
    let after = self.run_of(end, is_space)
    if after < n && text[after] == '=' {
      self.sink.push(pos, end, attribute)
      self.pos = end
      return Assign
    }
  }
  if c == '*' {
    self.pos = pos + 1
    self.splat(None)
    return Content
  }
  self.content()
}

///|
/// An attribute value: a string, `true`, `false` or `nil`, or Ruby.
fn Line::value(self : Line, next : Step) -> Step {
  let text = self.text
  let pos = self.pos
  let c = text[pos]
  if c is ('"' | '\'') {
    self.quoted(c, next)
    return next
  }
  for word in ["true", "false", "nil"] {
    let end = pos + word.length()
    if text[pos:].has_prefix(word) &&
      (end >= text.length() || !is_word(text[end])) {
      self.sink.push(pos, end, keyword)
      self.pos = end
      return next
    }
  }
  let close = match (next, self.state.stack) {
    (InBrackets, More(Brackets(close~, ..), ..)) => Some(close)
    _ => None
  }
  self.splat(close)
  next
}

///|
/// After a tag: `=` Ruby, `:` and an inline tag, or text.
fn Line::content(self : Line) -> Step {
  let text = self.text
  let pos = self.pos
  let n = text.length()
  if text[pos] == '=' {
    let end = if text[pos:].has_prefix("==") { pos + 2 } else { pos + 1 }
    self.sink.push(pos, end, operator)
    self.pos = end
    return RubyRest
  }
  if text[pos] == '/' && pos + 1 == n {
    self.pos = n
    return Start
  }
  if text[pos] == ':' {
    self.sink.push(pos, pos + 1, operator)
    self.pos = pos + 1
    return Start
  }
  self.open_text(pos)
}

///|
/// Inside attributes in brackets.
fn Line::in_brackets(self : Line) -> Step {
  let text = self.text
  let pos = self.pos
  let c = text[pos]
  if self.state.stack is More(Brackets(close~, line~, ..), ..) && c == close {
    ignore(self.pop_frame())
    self.set_line(line)
    self.pos = pos + 1
    return Attributes
  }
  if c == ':' || is_name_start(c) {
    let end = self.run_of(pos + 1, c => is_name(c) || c is (':' | '.'))
    self.sink.push(pos, end, attribute)
    self.pos = end
    return BracketAssign
  }
  self.pos = char_end(text, pos)
  InBrackets
}

///|
/// A string from its opening quote, or from the start of the line's text
/// when `opened` on an earlier line, with `#{...}` as Ruby. It ends at the
/// line's end if not before; a `\` there continues it on the next line, where
/// `next` reads on after it.
fn Line::quoted(
  self : Line,
  quote : UInt16,
  next : Step,
  opened~ : Bool = false,
) -> Unit {
  let text = self.text
  let n = text.length()
  let mut start = self.pos
  let mut i = if opened { start } else { start + 1 }
  while i < n {
    let c = text[i]
    if c == '\\' && i == n - 1 {
      self.sink.push(start, i, string)
      self.push_frame(
        Continuation(indented=self.indented, after=self.state.line),
      )
      self.set_line(Quoted(quote~, wrapper=next is InBrackets))
      self.pos = n
      return
    }
    if c == '\\' {
      i += 2
      continue
    }
    if c == quote {
      self.sink.push(start, i + 1, string)
      self.pos = i + 1
      return
    }
    if c == '#' && i + 1 < n && text[i + 1] == '{' {
      self.sink.push(start, i, string)
      self.pos = i + 2
      self.interpolation()
      start = self.pos
      i = start
      continue
    }
    i += 1
  }
  self.sink.push(start, n, string)
  self.pos = n
}

///|
/// After `#{`: Ruby up to the `}` that closes it outside a string.
fn Line::interpolation(self : Line) -> Unit {
  let text = self.text
  let n = text.length()
  // What is open inside the interpolation, innermost last: `"` or `'` for a
  // string and `{` for a brace or a `#{` inside one. Allocated only when
  // something opens.
  let mut stack : Array[UInt16]? = None
  let mut i = self.pos
  while i < n {
    let c = text[i]
    let top = match stack {
      Some(stack) => stack.last()
      None => None
    }
    match top {
      Some(quote) if quote is ('"' | '\'') =>
        if c == '\\' {
          i += 1
        } else if c == quote {
          popped(stack)
        } else if quote == '"' && c == '#' && i + 1 < n && text[i + 1] == '{' {
          stack = Some(pushed(stack, '{'))
          i += 1
        }
      Some(_) =>
        if c == '{' {
          stack = Some(pushed(stack, '{'))
        } else if c == '}' {
          popped(stack)
        } else if c is ('"' | '\'') {
          stack = Some(pushed(stack, c))
        }
      None =>
        if c == '}' {
          self.ruby(i)
          self.pos = i + 1
          return
        } else if c is ('"' | '\'') {
          stack = Some(pushed(stack, c))
        }
    }
    i += 1
  }
  self.ruby(n)
}

///|
/// Ruby over `pos..end` in the shared Ruby state.
fn Line::ruby(self : Line, end : Int32) -> Unit {
  let index = self.languages.index("ruby")
  if index >= 0 {
    let ruby = self.languages.tokenizers[index]
    let state = self.state.ruby.unwrap_or(ruby.initial)
    let next = self.sink.embed(self.pos, ruby, self.text[self.pos:end], state)
    let next = if next == ruby.initial { None } else { Some(next) }
    self.state = { ..self.state, ruby: next, }
  }
  self.pos = end
}

///|
/// A Ruby value up to a space outside brackets and strings, or `close`
/// (not in CodeMirror, which lets Ruby read the closing bracket), in
/// Ruby's initial state.
fn Line::splat(self : Line, close : UInt16?) -> Unit {
  let text = self.text
  let n = text.length()
  let mut depth = 0
  let mut quote : UInt16 = 0
  let mut i = self.pos
  while i < n {
    let c = text[i]
    if quote != 0 {
      if c == '\\' {
        i += 1
      } else if c == quote {
        quote = 0
      }
    } else if c is ('"' | '\'') {
      quote = c
    } else if c is ('(' | '[' | '{') {
      depth += 1
    } else if depth > 0 && c is (')' | ']' | '}') {
      depth -= 1
    } else if depth == 0 && (is_space(c) || Some(c) == close) {
      break
    }
    i += 1
  }
  let index = self.languages.index("ruby")
  if index >= 0 {
    let ruby = self.languages.tokenizers[index]
    ignore(self.sink.embed(self.pos, ruby, text[self.pos:i], ruby.initial))
  }
  self.pos = i
}

///|
/// Text up to `end` as HTML, with `#{...}` as Ruby.
fn Line::text_run(self : Line, end : Int32) -> Unit {
  let text = self.text
  while self.pos < end {
    let start = self.pos
    let mut i = start
    while i < end {
      if text[i] == '#' &&
        i + 1 < end &&
        text[i + 1] == '{' &&
        (i == start || text[i - 1] != '\\') {
        break
      }
      i += 1
    }
    if i > start {
      let html = self.sink.embed(
        start,
        self.html,
        text[start:i],
        self.state.html,
      )
      self.state = { ..self.state, html, }
    }
    self.pos = i
    if i < end {
      self.pos = i + 2
      self.interpolation()
    }
  }
}

///|
/// A filter's line from `from`: its language over the text past the
/// block's indentation, with `#{...}` as Ruby.
fn Line::filter_segment(
  self : Line,
  from : Int32,
  first~ : Bool = false,
) -> Unit {
  let text = self.text
  let n = text.length()
  guard self.state.stack
    is More(Filter(indented~, after~, language~, inner~), tail~) else {
    self.pos = n
    return
  }
  let mut at = 0
  let mut column = 0
  while at < n && column < indented && is_space(text[at]) {
    column += if text[at] == '\t' { 4 - column % 4 } else { 1 }
    at += 1
  }
  // The filter's language sees each line from the filter's indentation, so
  // indentation past it is still the language's own; on the filter's first
  // line, text after its name, from that text.
  let start = if first { from } else { at }
  self.pos = n
  guard language >= 0 else { return }
  let tokenizer = self.languages.tokenizers[language]
  let mut inner = inner.unwrap_or(tokenizer.initial)
  let mut pos = start
  let mut i = start
  let following = (line : StringView) => {
    if line.length() == 0 || @syntax.leading_whitespace(line).0 >= indented {
      let mut k = 0
      let mut c = 0
      while k < line.length() && c < indented && is_space(line[k]) {
        c += if line[k] == '\t' { 4 - c % 4 } else { 1 }
        k += 1
      }
      Some(line[k:])
    } else {
      None
    }
  }
  while i <= n {
    if i == n || (text[i] == '#' && i + 1 < n && text[i + 1] == '{') {
      if i > pos || (i == n && pos == start) {
        inner = self.sink.embed(pos, tokenizer, text[pos:i], inner, following~)
      }
      if i == n {
        break
      }
      self.pos = i + 2
      self.interpolation()
      pos = self.pos
      i = pos
      continue
    }
    i += 1
  }
  self.pos = n
  self.state = {
    ..self.state,
    stack: tail.prepend(Filter(indented~, after~, language~, inner=Some(inner))),
  }
}

///|
/// The end of the character at `pos`: past both halves of a surrogate pair,
/// so that the next slice or token does not start inside it. Text is
/// well-formed UTF-16, so a leading surrogate always has its pair.
fn char_end(text : StringView, pos : Int32) -> Int32 {
  if text[pos].is_leading_surrogate() {
    pos + 2
  } else {
    pos + 1
  }
}

///|
/// `stack`, made if there is none yet, with `c` pushed on it.
fn pushed(stack : Array[UInt16]?, c : UInt16) -> Array[UInt16] {
  match stack {
    Some(stack) => {
      stack.push(c)
      stack
    }
    None => [c]
  }
}

///|
fn popped(stack : Array[UInt16]?) -> Unit {
  if stack is Some(stack) {
    ignore(stack.pop())
  }
}
