///|
/// A CodeMirror mode that highlights with the native tokenizer `tokenizer`
/// instead of a CodeMirror 5 mode.
///
/// Each line is tokenized whole, when CodeMirror asks for its first token,
/// and its tokens are then handed out one by one. A mode that reads ahead
/// sees the lines after the current one through CodeMirror's own lookahead,
/// so the editor re-highlights a line when a line it read changes. When the
/// mode is nested in another, as in `@mode.multiplexing_mode`, and is
/// handed the rest of a line or a line cut short, it reads that part as a
/// line of its own.
///
/// When the tokenizer has indentation rules (`@syntax.Tokenizer::indent`)
/// or an indentation (`@syntax.Tokenizer::indentation`), the mode indents
/// with them, from exact states, with `indent_unit` columns a level, and
/// their electric input re-indents as typed. Rules read the lines above a
/// line only when it is indented: highlighting just notes each line it
/// reads. Otherwise smart indentation keeps the previous line's.
/// `tab_size` is used only for a blank line handed over without a stream
/// before any other line.
///
/// The mode has no comment syntax of its own: pass `like` to take the
/// comment syntax and properties (such as `fold` and `closeBrackets`) of a
/// CodeMirror mode for the same language.
pub fn mode(
  tokenizer : @syntax.Tokenizer,
  name~ : String = "native",
  like? : @mode.Mode,
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 4,
) -> @mode.Mode {
  let indentation = tokenizer.indentation()
  let rules = tokenizer.indent_rules() is Some(_)
  let start_state = base => {
    (
      {
        tokenizer,
        state: tokenizer.initial,
        line: None,
        last: 0,
        tokens: [],
        next: 0,
        offset: 0,
        indentation,
        indent: None,
        rules,
        read: None,
        unit: imax(indent_unit, 0),
        base: imax(base, 0),
        tab_size: tab_or_default(tab_size),
      } : LineReader)
    as &@mode.ModeState
  }
  let electric = match tokenizer.indent_rules() {
    Some(rules) => Some(rules.electric())
    None => indentation.map(i => i.electric())
  }
  let electric_chars = match electric {
    Some(e) if e.chars() != "" => Some(e.chars())
    _ => None
  }
  let electric_input = match electric {
    Some(e) =>
      e
      .regexp_source()
      .map(source => @mode.ElectricInput::of(source, text => e.matches(text[:])))
    None => None
  }
  let has_indent = indentation is Some(_) || rules
  @mode.Mode::new(
    name,
    start_state,
    has_indent~,
    exact_indent=has_indent,
    independent_copies=true,
    electric_chars?,
    electric_input?,
    line_comment?=like.bind(like => like.line_comment),
    block_comment_start?=like.bind(like => like.block_comment_start),
    block_comment_end?=like.bind(like => like.block_comment_end),
    block_comment_lead?=like.bind(like => like.block_comment_lead),
    block_comment_continue?=like.bind(like => like.block_comment_continue),
    props=match like {
      Some(like) => like.props.copy()
      None => Map([])
    },
  )
}

///|
fn imax(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// A tab size of 0 counts as 8, as in `@mode.StringStream`.
fn tab_or_default(tab_size : Int32) -> Int32 {
  if tab_size <= 0 {
    8
  } else {
    tab_size
  }
}

///|
/// Define the CodeMirror mode `name` (by default `"native"`), which
/// highlights the language its spec's `language` option names, looked up in
/// `registry`: `{ name: "native", language: "moonbit" }`. Each editor gets
/// its own tokenizer. A language the registry does not have is plain text.
///
/// The native mode borrows the comment syntax and properties of the
/// CodeMirror mode or MIME type the spec's `like` option names, or else of
/// the one registered under the language's own name (not the alias the spec
/// used), if any, so commenting and
/// folding work as they do there: `{ name: "native", language: "c", like:
/// "text/x-csrc" }`.
pub fn define_mode(
  registry : @syntax.Registry,
  name~ : String = "native",
) -> Unit {
  @mode.define_mode(name, (config, spec) => {
    guard spec.get_string("language") is Some(language) &&
      registry.tokenizer(language) is Some(tokenizer) else {
      return @mode.null_mode()
    }
    let like_spec = @mode.ModeSpec::new(
      spec.get_string("like").unwrap_or(tokenizer.name),
    )
    let like_name = @mode.resolve_mode(like_spec).name
    // Borrowing builds the other mode, which may itself borrow. The config
    // it is built with says so, and a native mode built with it does not
    // borrow, so a chain of borrowing ends.
    let like = if !config.extra.contains(borrowing) &&
      like_name != name &&
      @mode.has_mode(like_name) {
      let extra = config.extra.copy()
      extra[borrowing] = Json::boolean(true)
      Some(@mode.get_mode({ ..config, extra, }, like_spec))
    } else {
      None
    }
    mode(
      tokenizer,
      name~,
      like?,
      indent_unit=config.indent_unit,
      tab_size=config.tab_size,
    )
  })
}

///|
/// The key in a mode config that marks a mode built for a native mode to
/// borrow from.
let borrowing : String = "nativeModeBorrowing"

///|
/// The tokenizer's state at the start of the line being read, and the
/// tokens of that line once it has been read.
priv struct LineReader {
  tokenizer : @syntax.Tokenizer
  // The state after the last line read.
  mut state : @syntax.TokenizerState
  // The string whose tokens `tokens` holds. Only compared, never read.
  mut line : String?
  // Where the stream was when the last token was handed out: the tokens
  // serve only a stream that has not moved back.
  mut last : Int32
  // The tokens of the line being read. Replaced, never changed, so a copy
  // can share it.
  mut tokens : Array[@syntax.Token]
  // The first token not yet handed out.
  mut next : Int32
  // Where the tokenized text starts in the stream's string.
  mut offset : Int32
  // The tokenizer's indentation, if any.
  indentation : @syntax.Indentation?
  // The indentation state at the start of the line being read: `None`
  // until the first line, which starts it with that line's tab size.
  mut indent : @syntax.IndentState?
  // Whether the tokenizer has indentation rules.
  rules : Bool
  // With rules, the lines read so far, the last first.
  mut read : Read?
  // Columns a level, at least 0 (`indentUnit` rebuilds the mode).
  unit : Int32
  // The column the document's top level starts at.
  base : Int32
  // The tab size of the last stream read, for a blank line handed over
  // without one.
  mut tab_size : Int32
}

///|
/// A line the mode read, for indentation rules to read again: its whole
/// text, where the part read starts, and the state there.
priv struct Read {
  text : String
  from : Int32
  before : @syntax.TokenizerState
  earlier : Read?
}

///|
fn LineReader::config(
  self : LineReader,
  tab_size : Int32,
) -> @syntax.IndentConfig {
  @syntax.IndentConfig::new(
    unit=self.unit,
    tab_size=tab_or_default(tab_size),
    base=self.base,
  )
}

///|
/// Advance the indentation state over a finished line.
fn LineReader::advance(
  self : LineReader,
  before : @syntax.TokenizerState,
  facts : @syntax.LineFacts,
  tab_size : Int32,
) -> Unit {
  guard self.indentation is Some(indentation) else { return }
  self.tab_size = tab_or_default(tab_size)
  let config = self.config(tab_size)
  let state = match self.indent {
    Some(state) => state
    None => indentation.initial(config)
  }
  self.indent = Some(state.advance(before, facts, self.state, config))
}

///|
/// Tokenize a blank line, with lookahead when there is a stream, and
/// advance the indentation over it once.
fn LineReader::blank(self : LineReader, stream : @mode.StringStream?) -> Unit {
  let before = self.state
  let sink = match stream {
    Some(stream) =>
      @syntax.TokenSink::new(Repair, next_line=n => {
        stream.look_ahead(n).map(line => line[:])
      })
    None => @syntax.TokenSink::new(Repair)
  }
  self.state = self.tokenizer.tokenize_line("", before, sink)
  self.line = None
  self.last = 0
  self.tokens = []
  self.next = 0
  if self.indentation is Some(_) {
    let tab_size = match stream {
      Some(stream) => stream.tab_size
      None => self.tab_size
    }
    self.advance(before, @syntax.LineFacts::new("", [], tab_size~), tab_size)
  }
}

///|
impl @mode.ModeState for LineReader with fn copy(self) {
  { ..self, }
}

///|
/// Tokenize the stream's string from `offset` to its end, as one line.
fn LineReader::read(
  self : LineReader,
  stream : @mode.StringStream,
  offset : Int32,
) -> Unit {
  let sink = @syntax.TokenSink::new(Repair, next_line=n => {
    stream.look_ahead(n).map(line => line[:])
  })
  let before = self.state
  self.state = self.tokenizer.tokenize_line(
    stream.string[offset:],
    before,
    sink,
  )
  if self.rules {
    self.tab_size = tab_or_default(stream.tab_size)
    self.read = Some({
      text: stream.string,
      from: offset,
      before,
      earlier: self.read,
    })
  }
  if self.indentation is Some(_) {
    self.advance(before, facts_of(stream, offset, sink), stream.tab_size)
  }
  self.line = Some(stream.string)
  self.last = offset
  self.tokens = sink.take()
  self.next = 0
  self.offset = offset
}

///|
/// The facts of a line read from `offset` in the stream's string, measured
/// over the whole string, so tab stops fall where CodeMirror's do. Text
/// before `offset` belongs to a host and counts as embedded. (A host that
/// hides a prefix with `hide_first_chars` makes CodeMirror subtract the
/// prefix's width from every column; these columns keep it.)
fn facts_of(
  stream : @mode.StringStream,
  offset : Int32,
  sink : @syntax.TokenSink,
) -> @syntax.LineFacts {
  let shift = offset
  let text = stream.string[:]
  if shift == 0 {
    return @syntax.LineFacts::new(
      text,
      sink.tokens(),
      tab_size=stream.tab_size,
      embedded=sink.embedded(),
    )
  }
  let tokens = sink
    .tokens()
    .map(token => {
      ..token,
      start: token.start + shift,
      end: token.end + shift,
    })
  let embedded = [(0, shift)]
  for range in sink.embedded() {
    embedded.push((range.0 + shift, range.1 + shift))
  }
  @syntax.LineFacts::new(
    text,
    tokens[:],
    tab_size=stream.tab_size,
    embedded=embedded[:],
  )
}

///|
/// Note where the stream is, and forget the line once the stream has
/// reached its end, so the states CodeMirror saves at line ends stay small.
fn LineReader::finish(self : LineReader, stream : @mode.StringStream) -> Unit {
  self.last = stream.pos
  if stream.pos >= stream.string.length() {
    self.line = None
    self.last = 0
    self.tokens = []
    self.next = 0
  }
}

///|
impl @mode.ModeState for LineReader with fn token(self, stream) {
  let length = stream.string.length()
  if stream.sol() {
    self.read(stream, stream.line_start.clamp(min=0, max=length))
  } else if !(self.line is Some(line) &&
    (physical_equal(line, stream.string) || line == stream.string) &&
    stream.pos >= self.last) {
    // A mode this one is nested in hands it the rest of a line, or the
    // rest of a line it cut short: read that as a line of its own.
    self.read(stream, stream.pos.clamp(min=0, max=length))
  }
  while self.next < self.tokens.length() &&
        self.offset + self.tokens[self.next].end <= stream.pos {
    self.next += 1
  }
  guard self.next < self.tokens.length() else {
    stream.skip_to_end()
    self.finish(stream)
    return None
  }
  let token = self.tokens[self.next]
  let start = (self.offset + token.start).clamp(min=0, max=length)
  if stream.pos < start {
    // A gap: plain text up to the next token.
    stream.pos = start
    self.last = start
    return None
  }
  stream.pos = (self.offset + token.end).clamp(min=stream.pos + 1, max=length)
  self.next += 1
  self.finish(stream)
  Some(style(token.tag))
}

///|
impl @mode.ModeState for LineReader with fn blank_line(self) {
  self.blank(None)
  None
}

///|
impl @mode.ModeState for LineReader with fn blank_line_in(self, stream) {
  self.blank(Some(stream))
  Handled(None)
}

///|
/// The rules' or indenter's answer. The target line is `line` when it ends
/// with `text_after`, else `text_after` (JavaScript callers may pass only
/// that).
impl @mode.ModeState for LineReader with fn indent_decision(
  self,
  text_after,
  line,
  tab_size,
) {
  let config = self.config(tab_size)
  let target = if line.has_suffix(text_after) { line } else { text_after }
  let answer = if self.rules {
    let mut next = self.read
    let above = Iter(() => {
      guard next is Some(read) else { return None }
      next = read.earlier
      Some(@syntax.Above::{
        text: read.text[:],
        from: read.from,
        before: read.before,
      })
    })
    guard self.tokenizer.indent(target, self.state, above, config)
      is Some(answer) else {
      return None
    }
    answer
  } else {
    guard self.indentation is Some(indentation) else { return None }
    let state = match self.indent {
      Some(state) => state
      None => indentation.initial(config)
    }
    state.suggest(self.state, @syntax.Target::new(target), config)
  }
  Some(
    match answer {
      Column(n) => Column(n)
      Default => Default
      Keep => Keep
      Pass => Pass
    },
  )
}

///|
/// `indent_decision` as a column, for callers of the plain interface.
impl @mode.ModeState for LineReader with fn indent(self, text_after, line) {
  match
    @mode.ModeState::indent_decision(self, text_after, line, self.tab_size) {
    Some(Column(n)) => Some(n)
    _ => None
  }
}

///|
impl @mode.ModeState for LineReader with fn get(self, key) {
  match key {
    "state" => Json::string(self.state.to_string())
    "language" => Json::string(self.tokenizer.name)
    _ => Json::null()
  }
}

///|
/// The CodeMirror 5 style classes for `tag`, so CodeMirror's themes color
/// native tokens.
pub fn style(tag : @syntax.Tag) -> String {
  let declaration = tag.has(Declaration)
  let builtin = tag.has(Builtin)
  match tag.token_type() {
    Keyword => "keyword"
    Variable =>
      if declaration {
        "def"
      } else if tag.has(Readonly) {
        "atom"
      } else if builtin {
        "builtin"
      } else {
        "variable"
      }
    Function =>
      if declaration {
        "def"
      } else if builtin {
        "builtin"
      } else {
        "variable-2"
      }
    Type => if builtin { "builtin" } else { "type" }
    Property => "property"
    String => "string"
    Number => "number"
    Comment => "comment"
    Operator => "operator"
    Punctuation => "bracket"
    Tag => "tag"
    Attribute => "attribute"
    Regexp => "string-2"
    Escape => "string-2"
    Meta => "meta"
    Heading => "header"
    Link => "link"
    Emphasis => "em"
    Strong => "strong"
    Quote => "quote"
    Inserted => "positive"
    Deleted => "negative"
    Invalid => "error"
  }
}
