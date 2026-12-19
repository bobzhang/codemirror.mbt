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
#derive(Eq, Hash, Debug)
priv enum Construct {
  NoConstruct
  /// Inside `(...)` attributes, in a value when `value` is set; `named_type`
  /// when the last attribute name was `type`.
  Attrs(Value?, named_type~ : Bool)
  /// Mixin arguments: before their `(` while `js` is `None`, then
  /// JavaScript in state `js`, up to the `)` that ends them.
  Args(js~ : @javascript.State?)
  /// Inside `#{...}`: JavaScript in state `js`, up to the `}` that ends it;
  /// `call` for a mixin call `+#{name}`, whose arguments come after it.
  Interp(js~ : @javascript.State, call~ : Bool)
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
  /// JavaScript's state after the value read so far.
  js : @javascript.State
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
/// JavaScript over `pos..end` from `state`, and where it stopped before
/// the delimiter that ends an `expression`, if it did.
fn Line::js(
  self : Line,
  end : Int32,
  state : @javascript.State,
) -> (@javascript.State, Int32?) {
  match
    @javascript.run(JavaScript, self.text[:end], self.pos, state, self.sink) {
    (next, Hole(at)) => {
      self.pos = at
      (next, Some(at))
    }
    (next, _) => {
      self.pos = end
      (next, None)
    }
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
  if self.construct is Interp(js~, call~) {
    self.interpolation(js, call)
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
      // `when`'s expression, up to its `:`, which the next token reads.
      self.js_line = false
      self.js_line_colon = false
      let colon = @javascript.expression(Colon)
      match @javascript.run(JavaScript, text, pos, colon, self.sink) {
        (_, Hole(at)) => {
          self.pos = at
          if at > pos {
            return
          }
        }
        _ => {
          self.pos = n
          return
        }
      }
    } else {
      ignore(self.js(n, @javascript.initial))
      self.js_line = false
      return
    }
  }
  match self.construct {
    Args(js=Some(js)) => {
      self.arguments(js)
      return
    }
    Args(js=None) if text[pos] == '(' => {
      self.push(pos + 1, punctuation)
      self.arguments(@javascript.expression(Paren))
      return
    }
    Args(js=None) => self.construct = NoConstruct
    _ => ()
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
      self.construct = Args(js=None)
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
    self.construct = Interp(js=@javascript.hole, call=false)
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
      self.construct = Interp(js=@javascript.hole, call=true)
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
    // `=>` and `==` are JavaScript.
    if name > start &&
      text[after:] is ['=', ..] &&
      !(text[after + 1:] is ['=' | '>', ..]) {
      return
    }
  }
  self.construct = Args(js=None)
}

///|
/// Mixin arguments after their `(`: JavaScript from `js` up to the `)` that
/// ends them, which may be on a later line.
fn Line::arguments(self : Line, js : @javascript.State) -> Unit {
  match @javascript.run(JavaScript, self.text, self.pos, js, self.sink) {
    (_, Hole(at)) => {
      self.pos = at
      self.push(at + 1, punctuation)
      self.construct = NoConstruct
    }
    (next, _) => {
      self.pos = self.text.length()
      self.construct = Args(js=Some(next))
    }
  }
}

///|
/// Inside `#{...}`: JavaScript from `js` up to the `}` that ends it, which
/// may be on a later line.
fn Line::interpolation(
  self : Line,
  js : @javascript.State,
  call : Bool,
) -> Unit {
  match @javascript.run(JavaScript, self.text, self.pos, js, self.sink) {
    (_, Hole(at)) => {
      self.pos = at
      self.push(at + 1, punctuation)
      self.construct = NoConstruct
      self.call_after = call
    }
    (next, _) => {
      self.pos = self.text.length()
      self.construct = Interp(js=next, call~)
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
        let (js, hole) = self.js(end, v.js)
        if v.is_type {
          self.script_type(text[pos:self.pos])
        }
        if hole is Some(close) {
          // JavaScript found the `)` that ends the attributes, inside what
          // Pug's rules took for a bracket of the value.
          self.push(close + 1, punctuation)
          self.construct = NoConstruct
          return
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
            // An expression, which never holds a `)` outside brackets: the
            // value ends before it.
            js: @javascript.expression(Paren),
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
    // Outside strings, a comment is a space; `//`, or a `/*` not closed on
    // this line, ends the line's part of the value.
    if quote == 0 && c == '/' && text.get(i + 1) is Some('/' | '*' as kind) {
      match (kind, text[i + 2:].find("*/")) {
        ('*', Some(at)) => {
          i += 2 + at + 2
          continue
        }
        _ => break
      }
    }
    let after_dot = dotted
    if !@javascript.is_space(c) {
      dotted = false
    }
    if quote != 0 {
      if c == '\\' {
        i += 2
        continue
      }
      if c == quote {
        quote = 0
        complete = true
      }
      i += 1
      continue
    }
    // Brackets, ternaries and the next attribute count at depth 0 only;
    // operands and operators count at any depth.
    let top = nest.is_empty()
    match c {
      ')' if top =>
        return (i, { ..v, nest, complete, ternary, quote, dotted, }, Close)
      '(' | '[' | '{' => {
        nest = nest.prepend(closer(c))
        complete = false
        i += 1
      }
      ')' | ']' | '}' => {
        if nest is More(close, tail~) && c == close {
          nest = tail
        }
        complete = true
        i += 1
      }
      ',' => {
        if !top {
          complete = false
        }
        i += 1
      }
      c if @javascript.is_space(c) => i += 1
      '"' | '\'' | '`' => {
        if top && complete && ternary == 0 {
          return (i, { ..v, nest, complete, ternary, quote, dotted, }, Boundary)
        }
        quote = c
        i += 1
      }
      '0'..<='9' => {
        while i < n && (@javascript.is_ident_char(text[i]) || text[i] == '.') {
          i += 1
        }
        complete = true
      }
      '?' => {
        if i + 1 < n && text[i + 1] is ('.' | '?') {
          dotted = text[i + 1] == '.'
          i += 2
        } else {
          if top {
            ternary += 1
          }
          i += 1
        }
        complete = false
      }
      ':' => {
        if top && ternary > 0 {
          ternary -= 1
        }
        complete = false
        i += 1
      }
      c if @javascript.is_ident_start(c) => {
        if top && complete && ternary == 0 {
          return (i, { ..v, nest, complete, ternary, quote, dotted, }, Boundary)
        }
        let start = i
        while i < n && @javascript.is_ident_char(text[i]) {
          i += 1
        }
        complete = after_dot || !@javascript.expression_follows(text[start:i])
      }
      '.' => {
        dotted = true
        complete = false
        i += 1
      }
      // A postfix `++` or `--` leaves the operand complete.
      '+' | '-' if complete && i + 1 < n && text[i + 1] == c => i += 2
      // Where an operand may start, a regular expression.
      '/' if !complete && regexp_end(text, i) is Some(end) => {
        i = end
        complete = true
      }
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
/// Just past the regular expression whose `/` is at `from` and its flags,
/// if one ends on this line: escapes and `[...]` classes skipped, its
/// parentheses outside classes balanced (a regular expression cannot hold
/// a `)` it did not open), and not empty (`//` and `/*` start comments).
fn regexp_end(text : StringView, from : Int32) -> Int32? {
  let n = text.length()
  let mut class = false
  let mut depth = 0
  let mut i = from + 1
  guard i < n && !(text[i] is ('/' | '*')) else { return None }
  while i < n {
    match text[i] {
      '\\' => i += 2
      '[' => {
        class = true
        i += 1
      }
      ']' => {
        class = false
        i += 1
      }
      '(' if !class => {
        depth += 1
        i += 1
      }
      ')' if !class => {
        if depth == 0 {
          return None
        }
        depth -= 1
        i += 1
      }
      '/' if !class => {
        guard depth == 0 else { return None }
        i += 1
        while i < n && @javascript.is_ident_char(text[i]) {
          i += 1
        }
        return Some(i)
      }
      _ => i += 1
    }
  }
  None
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
