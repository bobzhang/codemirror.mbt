///|
/// Pug (formerly Jade) as a `Mode[State]`, following CodeMirror's `pug`
/// mode.
///
/// Tags, `#id` and `.class` shorthands, attributes in `(...)`, keywords
/// (`if`, `each ... in`, `case`, `when`, `mixin`, `block`, `include` and
/// the rest), mixin calls, `doctype`, comments and piped or inline text
/// are Pug's own. JavaScript highlights code after `-`, `=` and `!=`, the
/// expressions after keywords, attribute values, mixin arguments and
/// `#{...}`; the lexer finds where each expression ends, and JavaScript
/// sees only that text. The block after `script.`, `style.` or a filter
/// such as `:markdown`, indented under it, is JavaScript, CSS or the
/// filter's language, and a line starting with `<` is `htmlmixed`.
///
/// `resolve` finds those languages by name when they are first needed;
/// a name it does not know leaves its text plain, or a string for blocks.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new(
    "pug",
    initial={ block: NoBlock, construct: NoConstruct, last_tag: Other, },
    // A block's language may read one line ahead, as Markdown does.
    lookahead=1,
    tokenize_line=(text, state, sink) => {
      let line = Line::{
        text,
        sink,
        languages,
        indentation: @syntax.leading_whitespace(text).0,
        pos: 0,
        block: state.block,
        construct: state.construct,
        last_tag: state.last_tag,
        js_line: false,
        js_line_colon: false,
        rest_of_line: None,
        each: false,
        call_after: false,
        inner_for_line: false,
        type_attribute: state.construct is Attrs(_, named_type=true),
      }
      line.run()
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  block : Block
  construct : Construct
  last_tag : LastTag
}

///|
/// The block of lines indented under a line that opened one.
#derive(Eq, Hash, Debug)
priv enum Block {
  NoBlock
  /// Each line indented past `indent` is one token, or plain text when
  /// `tag` is `None`: a comment's lines, or a block with no language.
  Lines(indent~ : Int32, tag~ : @syntax.Tag?)
  /// Lines indented past `indent` are in the language at index
  /// `language`, in state `inner` (`None` before its first line).
  Language(indent~ : Int32, language~ : Int32, inner~ : @syntax.TokenizerState?)
}

///|
/// JavaScript that continues on the next line, with its state there
/// (`None` for the initial state).
#derive(Eq, Hash, Debug)
priv enum Open {
  /// Code, where brackets count.
  Code
  /// A template literal.
  Template
  /// A `/* */` comment.
  Comment
}

///|
#derive(Eq, Hash, Debug)
priv enum Construct {
  NoConstruct
  /// Inside `(...)` attributes, in a value when `value` is set; `named_type`
  /// when the last attribute name was `type`.
  Attrs(Value?, named_type~ : Bool)
  /// Mixin arguments, with `depth` parentheses open.
  Args(depth~ : Int32, js~ : @syntax.TokenizerState?, open~ : Open)
  /// Inside `#{...}`, with `depth` braces open past its own; `call` for
  /// a mixin call `+#{name}`, whose arguments come after it.
  Interp(
    depth~ : Int32,
    js~ : @syntax.TokenizerState?,
    call~ : Bool,
    open~ : Open,
  )
}

///|
/// An attribute value being read: what decides where it ends.
#derive(Eq, Hash, Debug)
priv struct Value {
  /// The closing brackets of those open, innermost first.
  nest : @list.List[UInt16]
  /// The value read so far could end the expression.
  complete : Bool
  /// `?` without its `:`.
  ternary : Int32
  /// The quote of an open string, or 0.
  quote : UInt16
  js : @syntax.TokenizerState?
  /// The value of a `script`'s `type`.
  is_type : Bool
  /// After `.` or `?.`, maybe with spaces or a line break since: the next
  /// name is a property, never an operator word.
  dotted : Bool
}

///|
/// The last tag, as far as a following `.` block cares.
#derive(Eq, Hash, Debug)
priv enum LastTag {
  Other
  /// `script`, whose type is JavaScript when `js`.
  Script(js~ : Bool)
  Style
}

///|
/// Languages resolved so far, memoized per exact name, so a state stores
/// only a small index.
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
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  languages : Languages
  /// The line's indentation in columns.
  indentation : Int32
  mut pos : Int32
  mut block : Block
  mut construct : Construct
  mut last_tag : LastTag
  /// The rest of the line is JavaScript, up to a `:` when `js_line_colon`.
  mut js_line : Bool
  mut js_line_colon : Bool
  /// The rest of the line is one token.
  mut rest_of_line : @syntax.Tag?
  /// After `each` or `for`, before `in`.
  mut each : Bool
  /// After a mixin call's `+#{...}`.
  mut call_after : Bool
  /// The rest of the line is the block's language (after `<`).
  mut inner_for_line : Bool
  /// The last attribute name was `type`.
  mut type_attribute : Bool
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
fn is_ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '$') || c >= 0x80
}

///|
fn is_ident(c : UInt16) -> Bool {
  is_ident_start(c) || c is ('0'..<='9')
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
/// Whether `word` is at `pos`, followed by a word boundary.
fn Line::word_at(self : Line, pos : Int32, word : String) -> Bool {
  let end = pos + word.length()
  self.text[pos:].has_prefix(word) &&
  (end >= self.text.length() || !is_word(self.text[end]))
}

///|
fn Line::state(self : Line) -> State {
  { block: self.block, construct: self.construct, last_tag: self.last_tag, }
}

///|
fn Line::run(self : Line) -> State {
  let n = self.text.length()
  if n == 0 {
    // A blank line is part of a block, and its language sees it.
    if self.block is Language(indent~, language~, inner~) {
      self.block = Language(
        indent~,
        language~,
        inner=self.embed_block(language, inner, 0),
      )
    }
    return self.state()
  }
  match self.block {
    Language(indent~, language~, inner~) if self.indentation > indent => {
      let from = hidden(self.text, indent)
      self.block = Language(
        indent~,
        language~,
        inner=self.embed_block(language, inner, from),
      )
      return self.state()
    }
    Lines(indent~, tag~) if self.indentation > indent => {
      if tag is Some(tag) {
        self.sink.push(@syntax.leading_whitespace(self.text).1, n, tag)
      }
      return self.state()
    }
    NoBlock => ()
    _ => self.block = NoBlock
  }
  while self.pos < n {
    self.token()
  }
  self.state()
}

///|
/// Where a line of a block opened at `indent` starts for its language: two
/// columns past `indent`, or at its text when that comes first.
fn hidden(text : StringView, indent : Int32) -> Int32 {
  let (column, start) = @syntax.leading_whitespace(text)
  let target = if indent + 2 < column { indent + 2 } else { column }
  let mut i = 0
  let mut at = 0
  while i < start && at < target {
    // Columns as `leading_whitespace` counts them, with tabs of four.
    at += if text[i] == '\t' { 4 - at % 4 } else { 1 }
    i += 1
  }
  i
}

///|
/// Run the block's language over the rest of the line from `from`. Its
/// lookahead sees the block's following lines the same way.
fn Line::embed_block(
  self : Line,
  language : Int32,
  inner : @syntax.TokenizerState?,
  from : Int32,
) -> @syntax.TokenizerState? {
  let tokenizer = self.languages.tokenizers[language]
  let state = inner.unwrap_or(tokenizer.initial)
  let indent = match self.block {
    Language(indent~, ..) => indent
    _ => self.indentation
  }
  let next = self.sink.embed(from, tokenizer, self.text[from:], state, following=line => {
    if line.length() == 0 {
      Some(line)
    } else if @syntax.leading_whitespace(line).0 > indent {
      Some(line[hidden(line, indent):])
    } else {
      None
    }
  })
  Some(next)
}

///|
/// Open a block at this line's indentation in `name`, or a block of
/// strings when nothing resolves it.
fn Line::open_block(self : Line, name : String?) -> Unit {
  let indent = self.indentation
  let language = match name {
    Some(name) => self.languages.index(name)
    None => -1
  }
  self.block = if language >= 0 {
    Language(indent~, language~, inner=None)
  } else {
    Lines(indent~, tag=Some(string))
  }
}

///|
/// JavaScript over `pos..end` from `state`; `None` is its initial state, and
/// stays `None` when nothing resolves JavaScript.
fn Line::js(
  self : Line,
  end : Int32,
  state : @syntax.TokenizerState?,
) -> @syntax.TokenizerState? {
  let start = self.pos
  self.pos = end
  let index = self.languages.index("javascript")
  guard index >= 0 else { return None }
  let tokenizer = self.languages.tokenizers[index]
  let state = state.unwrap_or(tokenizer.initial)
  let next = self.sink.embed(start, tokenizer, self.text[start:end], state)
  if next == tokenizer.initial {
    None
  } else {
    Some(next)
  }
}

///|
fn Line::push(self : Line, end : Int32, t : @syntax.Tag) -> Unit {
  self.sink.push(self.pos, end, t)
  self.pos = end
}

///|
/// One token, by CodeMirror's rules in their order.
fn Line::token(self : Line) -> Unit {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  if self.inner_for_line {
    match self.block {
      Language(indent~, language~, inner~) =>
        self.block = Language(
          indent~,
          language~,
          inner=self.embed_block(language, inner, pos),
        )
      Lines(tag=Some(t), ..) => self.sink.push(pos, n, t)
      _ => ()
    }
    self.pos = n
    return
  }
  if self.rest_of_line is Some(t) {
    let start = self.run_of(pos, is_space)
    self.sink.push(start, n, t)
    self.pos = n
    return
  }
  if self.construct is Interp(depth~, js~, call~, open~) {
    self.interpolation(depth, js, call, open)
    return
  }
  if self.each {
    if text[pos:] is [' ', ..] && self.word_at(pos + 1, "in") {
      self.sink.push(pos + 1, pos + 3, keyword)
      self.pos = pos + 3
      self.each = false
      self.js_line = true
      return
    }
    if pos > 0 {
      let mut end = pos + 1
      while end < n && !(text[end] == ' ' && self.word_at(end + 1, "in")) {
        end += 1
      }
      self.sink.push(self.run_of(pos, is_space), end, variable)
      self.pos = end
      return
    }
    self.each = false
  }
  if self.construct is Attrs(value, ..) {
    self.attributes(value)
    return
  }
  if self.js_line {
    if self.js_line_colon {
      match scan_js(text, pos, 0, Code, None, ':').0 {
        Some(colon) if colon == pos => {
          self.js_line = false
          self.js_line_colon = false
        }
        Some(colon) => {
          ignore(self.js(colon, None))
          return
        }
        None => {
          ignore(self.js(n, None))
          self.js_line = false
          return
        }
      }
    } else {
      ignore(self.js(n, None))
      self.js_line = false
      return
    }
  }
  if self.construct is Args(depth~, js~, open~) {
    if depth == 0 && text[pos] != '(' {
      self.construct = NoConstruct
    } else {
      self.arguments(depth, js, open)
      return
    }
  }
  if self.call_after {
    self.call_after = false
    self.start_arguments()
    return
  }
  if self.words() {
    return
  }
  let c = text[pos]
  match c {
    ':' if self.run_of(pos + 1, c => is_word(c) || c == '-') > pos + 1 => {
      let end = self.run_of(pos + 1, c => is_word(c) || c == '-')
      let name = text[pos + 1:end].to_owned()
      self.push(end, meta)
      self.open_block(Some(name))
    }
    '!' if text[pos:].has_prefix("!=") => {
      self.push(pos + 2, punctuation)
      self.js_line = true
    }
    '=' | '-' => {
      self.push(pos + 1, punctuation)
      self.js_line = true
    }
    '#' | '.' if self.run_of(pos + 1, c => is_word(c) || c == '-') > pos + 1 =>
      self.push(self.run_of(pos + 1, c => is_word(c) || c == '-'), attribute)
    '(' => {
      self.push(pos + 1, punctuation)
      self.construct = Attrs(None, named_type=false)
    }
    '&' if self.word_at(pos, "&attributes") => {
      self.push(pos + 11, keyword)
      self.construct = Args(depth=0, js=None, open=Code)
    }
    ' ' | '\t' if pos == 0 => self.pos = self.run_of(pos, is_space)
    '|' | ' ' if self.text_end(pos) is Some(end) => self.push(end, string)
    '<' => {
      self.open_block(Some("htmlmixed"))
      self.inner_for_line = true
    }
    _ if self.comment_end(pos) is Some(end) => {
      self.sink.push(self.run_of(pos, is_space), end, comment)
      self.pos = end
      self.block = Lines(indent=self.indentation, tag=Some(comment))
    }
    ':' => {
      self.push(pos + 1, punctuation)
      self.pos = self.run_of(self.pos, c => c == ' ')
    }
    '.' => {
      self.push(pos + 1, punctuation)
      match self.last_tag {
        Script(js=true) => self.open_block(Some("javascript"))
        Style => self.open_block(Some("css"))
        _ => self.open_block(None)
      }
    }
    _ => self.pos = char_end(text, pos)
  }
}

///|
/// `| text` or ` text`: the end of the text, or `None`.
fn Line::text_end(self : Line, pos : Int32) -> Int32? {
  let text = self.text
  if pos + 1 < text.length() {
    Some(text.length())
  } else {
    None
  }
}

///|
/// ` // comment`, possibly after spaces: its end, or `None`.
fn Line::comment_end(self : Line, pos : Int32) -> Int32? {
  let start = self.run_of(pos, c => c == ' ')
  if self.text[start:].has_prefix("//") {
    Some(self.text.length())
  } else {
    None
  }
}

///|
/// Keywords, `doctype`, `#{`, mixin calls and tags. Returns whether one
/// was read.
fn Line::words(self : Line) -> Bool {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  if self.word_at(pos, "yield") || self.word_at(pos, "default") {
    self.push(pos + (if text[pos] == 'y' { 5 } else { 7 }), keyword)
    return true
  }
  if text[pos:].has_prefix("doctype") {
    self.push(n, meta)
    return true
  }
  if text[pos:].has_prefix("#{") {
    self.push(pos + 2, punctuation)
    self.construct = Interp(depth=0, js=None, call=false, open=Code)
    return true
  }
  for word in ["case", "mixin", "while", "if", "unless"] {
    if self.word_at(pos, word) {
      self.push(pos + word.length(), keyword)
      self.js_line = true
      return true
    }
  }
  if self.word_at(pos, "else") {
    let end = if text[pos + 4:] is [' ', ..] && self.word_at(pos + 5, "if") {
      pos + 7
    } else {
      pos + 4
    }
    self.push(end, keyword)
    self.js_line = true
    return true
  }
  if self.word_at(pos, "when") {
    self.push(pos + 4, keyword)
    self.js_line = true
    self.js_line_colon = true
    return true
  }
  for word in ["extends", "extend", "include"] {
    if self.word_at(pos, word) {
      self.push(pos + word.length(), keyword)
      self.rest_of_line = Some(string)
      return true
    }
  }
  for word in ["append", "prepend"] {
    if self.word_at(pos, word) {
      self.push(pos + word.length(), keyword)
      self.rest_of_line = Some(variable)
      return true
    }
  }
  if self.word_at(pos, "block") {
    let after = self.run_of(pos + 5, c => c == ' ')
    let end = if self.word_at(after, "prepend") {
      after + 7
    } else if self.word_at(after, "append") {
      after + 6
    } else {
      after
    }
    self.push(end, keyword)
    self.rest_of_line = Some(variable)
    return true
  }
  if text[pos] == '+' {
    let end = self.run_of(pos + 1, c => is_word(c) || c == '-')
    if end > pos + 1 {
      self.push(end, variable)
      self.start_arguments()
      return true
    }
    if text[pos + 1:].has_prefix("#{") {
      self.push(pos + 3, punctuation)
      self.construct = Interp(depth=0, js=None, call=true, open=Code)
      return true
    }
  }
  let dash = if text[pos] == '-' {
    self.run_of(pos + 1, c => c == ' ')
  } else {
    pos
  }
  if self.word_at(dash, "each") || self.word_at(dash, "for") {
    self.push(dash + (if text[dash] == 'e' { 4 } else { 3 }), keyword)
    self.each = true
    return true
  }
  if is_word(text[pos]) {
    // A tag: a word, which may contain `-` and `:` but not end with them,
    // and a `/` for a self-closing tag.
    let mut end = self.run_of(pos, c => is_word(c) || c is ('-' | ':'))
    while !is_word(text[end - 1]) {
      end -= 1
    }
    let name = text[pos:end].to_lower()
    self.last_tag = match name {
      "script" => Script(js=true)
      "style" => Style
      _ => Other
    }
    if end < n && text[end] == '/' {
      end += 1
    }
    self.push(end, tag)
    return true
  }
  false
}

///|
/// After a mixin call: arguments in parentheses, unless they are named
/// attributes such as `(a=1)`.
fn Line::start_arguments(self : Line) -> Unit {
  let text = self.text
  let pos = self.pos
  if pos < text.length() && text[pos] == '(' {
    let start = self.run_of(pos + 1, c => c == ' ')
    let name = self.run_of(start, c => is_word(c) || c == '-')
    let after = self.run_of(name, c => c == ' ')
    if name > start && after < text.length() && text[after] == '=' {
      return
    }
  }
  self.construct = Args(depth=0, js=None, open=Code)
}

///|
/// Where JavaScript from `from`, with `depth` of `opener` and `open` open,
/// reaches a `closer` with none open, if on this line; and what is open at
/// the line's end. Brackets in strings, template literals (but not in their
/// `${...}`), regular expressions and comments do not count. A `/` starts a
/// regular expression where an operand may start, and is division after one.
fn scan_js(
  text : StringView,
  from : Int32,
  depth : Int32,
  open : Open,
  opener : UInt16?,
  closer : UInt16,
) -> (Int32?, Int32, Open) {
  let n = text.length()
  let mut depth = depth
  let mut open = open
  // Inside the `${...}` of template literals: the braces open in each,
  // innermost last. Allocated at the first `${`.
  let mut holes : Array[Int32]? = None
  // Whether an operand may start here, so that `/` is a regular expression.
  let mut operand = true
  let mut i = from
  while i < n {
    let c = text[i]
    match open {
      Comment => {
        if c == '*' && i + 1 < n && text[i + 1] == '/' {
          open = Code
          i += 1
        }
        i += 1
      }
      Template =>
        if c == '\\' {
          i += 2
        } else if c == '`' {
          open = Code
          operand = false
          i += 1
        } else if c == '$' && i + 1 < n && text[i + 1] == '{' {
          match holes {
            Some(stack) => stack.push(0)
            None => holes = Some([0])
          }
          open = Code
          operand = true
          i += 2
        } else {
          i += 1
        }
      Code =>
        if c is ('"' | '\'') {
          i += 1
          while i < n && text[i] != c {
            i += if text[i] == '\\' { 2 } else { 1 }
          }
          i += 1
          operand = false
        } else if c == '`' {
          open = Template
          i += 1
        } else if c == '/' && i + 1 < n && text[i + 1] == '/' {
          return (None, depth, Code)
        } else if c == '/' && i + 1 < n && text[i + 1] == '*' {
          open = Comment
          i += 2
        } else if c == '/' && operand {
          i = regexp_end(text, i)
          operand = false
        } else if holes is Some(stack) &&
          stack.last() is Some(braces) &&
          c == '}' {
          // The end of a `${...}`, or of a brace inside it.
          if braces == 0 {
            ignore(stack.pop())
            open = Template
          } else {
            stack[stack.length() - 1] = braces - 1
          }
          i += 1
        } else if holes is Some(stack) &&
          stack.last() is Some(braces) &&
          c == '{' {
          stack[stack.length() - 1] = braces + 1
          operand = true
          i += 1
        } else if c == closer && depth == 0 {
          return (Some(i), 0, Code)
        } else if opener is Some(o) && c == o {
          depth += 1
          operand = true
          i += 1
        } else if c == closer {
          depth -= 1
          operand = false
          i += 1
        } else if is_ident(c) {
          let start = i
          while i < n && is_ident(text[i]) {
            i += 1
          }
          let word = text[start:i]
          operand = is_operator_word(word) || word is ("return" | "case")
        } else if c is (')' | ']') {
          operand = false
          i += 1
        } else {
          if !is_space(c) {
            operand = c != '.'
          }
          i += 1
        }
    }
  }
  // A template literal's `${...}` open at the line's end is read on as code.
  (None, depth, open)
}

///|
/// The end of the regular expression literal starting with the `/` at
/// `from`: after its closing `/`, skipping escapes and `[...]` classes, or
/// the line's end.
fn regexp_end(text : StringView, from : Int32) -> Int32 {
  let n = text.length()
  let mut class = false
  let mut i = from + 1
  while i < n {
    let c = text[i]
    if c == '\\' {
      i += 2
      continue
    }
    if c == '[' {
      class = true
    } else if c == ']' {
      class = false
    } else if c == '/' && !class {
      return i + 1
    }
    i += 1
  }
  n
}

///|
/// Mixin arguments: JavaScript up to the `)` that closes the first `(`;
/// `depth` counts the parentheses open, that one included.
fn Line::arguments(
  self : Line,
  depth : Int32,
  js : @syntax.TokenizerState?,
  open : Open,
) -> Unit {
  let n = self.text.length()
  let (from, inside) = if depth == 0 {
    (self.pos + 1, 0)
  } else {
    (self.pos, depth - 1)
  }
  match scan_js(self.text, from, inside, open, Some('('), ')') {
    (Some(close), _, _) => {
      ignore(self.js(close, js))
      self.push(close + 1, punctuation)
      self.construct = NoConstruct
    }
    (None, inside, open) => {
      let js = self.js(n, js)
      self.construct = Args(depth=inside + 1, js~, open~)
    }
  }
}

///|
/// Inside `#{...}`: JavaScript up to the `}` that closes it.
fn Line::interpolation(
  self : Line,
  depth : Int32,
  js : @syntax.TokenizerState?,
  call : Bool,
  open : Open,
) -> Unit {
  let n = self.text.length()
  match scan_js(self.text, self.pos, depth, open, Some('{'), '}') {
    (Some(close), _, _) => {
      ignore(self.js(close, js))
      self.push(close + 1, punctuation)
      self.construct = NoConstruct
      self.call_after = call
    }
    (None, depth, open) => {
      let js = self.js(n, js)
      self.construct = Interp(depth~, js~, call~, open~)
    }
  }
}

///|
/// Inside `(...)` attributes: names, `=` or `!=`, values in JavaScript,
/// commas, up to the closing `)`.
fn Line::attributes(self : Line, value : Value?) -> Unit {
  let text = self.text
  let n = text.length()
  let mut value = value
  while self.pos < n {
    let pos = self.pos
    match value {
      Some(v) => {
        let (end, next, stop) = scan_value(text, pos, v)
        let js = self.js(end, v.js)
        if v.is_type {
          self.script_type(text[pos:end])
        }
        match stop {
          Continue => {
            self.construct = Attrs(
              Some({ ..next, js, }),
              named_type=self.type_attribute,
            )
            return
          }
          Boundary => value = None
          Close => {
            self.push(end + 1, punctuation)
            self.construct = NoConstruct
            return
          }
        }
      }
      None => {
        let c = text[pos]
        if c == ')' {
          self.push(pos + 1, punctuation)
          self.construct = NoConstruct
          return
        } else if is_space(c) {
          self.pos = self.run_of(pos, is_space)
        } else if c == ',' {
          self.push(pos + 1, punctuation)
        } else if c == '=' || text[pos:].has_prefix("!=") {
          self.push(pos + (if c == '=' { 1 } else { 2 }), operator)
          let is_type = self.last_tag is Script(..) && self.type_attribute
          value = Some({
            nest: @list.List([]),
            complete: false,
            ternary: 0,
            quote: 0,
            dotted: false,
            js: None,
            is_type,
          })
        } else if c == '!' {
          self.pos = pos + 1
        } else {
          let end = self.run_of(pos, c => !(c is ('=' | ',' | ')' | '!')))
          let mut last = end
          while is_space(text[last - 1]) {
            last -= 1
          }
          self.sink.push(pos, last, attribute)
          self.type_attribute = text[pos:last].to_lower() == "type"
          self.pos = end
        }
      }
    }
  }
  self.construct = Attrs(value, named_type=self.type_attribute)
}

///|
/// A piece of a `script`'s `type` value: as in CodeMirror, its last string,
/// if any, decides whether the following `.` block is JavaScript, which it
/// is when the type names JavaScript and CodeMirror knows the type.
fn Line::script_type(self : Line, value : StringView) -> Unit {
  let n = value.length()
  let mut last : StringView? = None
  let mut i = 0
  while i < n {
    let quote = value[i]
    if quote is ('"' | '\'' | '`') {
      let mut j = i + 1
      while j < n && value[j] != quote {
        j += if value[j] == '\\' { 2 } else { 1 }
      }
      let end = if j < n { j } else { n }
      last = Some(value[i + 1:end])
      i = end + 1
    } else {
      i += 1
    }
  }
  guard last is Some(kind) else { return }
  self.last_tag = Script(
    js=kind.to_lower().trim(chars=" \t")
      is ("text/javascript"
      | "application/javascript"
      | "application/x-javascript"),
  )
}

///|
/// Why an attribute value stopped.
priv enum Stop {
  /// At the end of the line, still open.
  Continue
  /// Before a name or string that starts the next attribute.
  Boundary
  /// At the `)` that closes the attributes.
  Close
}

///|
/// Words that leave an expression wanting an operand.
fn is_operator_word(word : StringView) -> Bool {
  word
  is ("new"
  | "typeof"
  | "void"
  | "delete"
  | "in"
  | "instanceof"
  | "await"
  | "yield"
  | "of")
}

///|
/// Read an attribute value from `from`. A name or string at bracket depth 0
/// after a complete expression starts the next attribute, as CodeMirror
/// decides by parsing the value so far.
fn scan_value(
  text : StringView,
  from : Int32,
  v : Value,
) -> (Int32, Value, Stop) {
  let n = text.length()
  let mut nest = v.nest
  let mut complete = v.complete
  let mut ternary = v.ternary
  let mut quote = v.quote
  let mut dotted = v.dotted
  let mut i = from
  while i < n {
    let c = text[i]
    let after_dot = dotted
    if !is_space(c) {
      dotted = false
    }
    if quote != 0 {
      if c == '\\' {
        i += 2
        continue
      }
      if c == quote {
        quote = 0
        if nest.is_empty() {
          complete = true
        }
      }
      i += 1
      continue
    }
    if nest is More(close, tail~) {
      if c is ('"' | '\'' | '`') {
        quote = c
      } else if c is ('(' | '[' | '{') {
        nest = nest.prepend(closer(c))
      } else if c == close {
        nest = tail
        if nest.is_empty() {
          complete = true
        }
      }
      i += 1
      continue
    }
    match c {
      ')' => return (i, { ..v, nest, complete, ternary, quote, dotted, }, Close)
      '(' | '[' | '{' => {
        nest = nest.prepend(closer(c))
        complete = false
        i += 1
      }
      ' ' | '\t' | ',' => i += 1
      '"' | '\'' | '`' => {
        if complete && ternary == 0 {
          return (i, { ..v, nest, complete, ternary, quote, dotted, }, Boundary)
        }
        quote = c
        i += 1
      }
      '0'..<='9' => {
        while i < n && (is_ident(text[i]) || text[i] == '.') {
          i += 1
        }
        complete = true
      }
      '?' => {
        if i + 1 < n && text[i + 1] is ('.' | '?') {
          dotted = text[i + 1] == '.'
          i += 2
        } else {
          ternary += 1
          i += 1
        }
        complete = false
      }
      ':' => {
        if ternary > 0 {
          ternary -= 1
        }
        complete = false
        i += 1
      }
      c if is_ident_start(c) => {
        if complete && ternary == 0 {
          return (i, { ..v, nest, complete, ternary, quote, dotted, }, Boundary)
        }
        let start = i
        while i < n && is_ident(text[i]) {
          i += 1
        }
        complete = after_dot || !is_operator_word(text[start:i])
      }
      '.' => {
        dotted = true
        complete = false
        i += 1
      }
      // A postfix `++` or `--` leaves the operand complete.
      '+' | '-' if complete && i + 1 < n && text[i + 1] == c => i += 2
      _ => {
        complete = false
        i += 1
      }
    }
  }
  (n, { ..v, nest, complete, ternary, quote, dotted, }, Continue)
}

///|
fn closer(c : UInt16) -> UInt16 {
  match c {
    '(' => ')'
    '[' => ']'
    _ => '}'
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
