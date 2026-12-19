///|
/// A CodeMirror mode that highlights with the native tokenizer `tokenizer`
/// instead of a CodeMirror 5 mode.
///
/// Each line is tokenized whole, when CodeMirror asks for its first token,
/// and its tokens are then handed out one by one. A mode that reads ahead
/// sees the lines after the current one through CodeMirror's own lookahead,
/// so the editor re-highlights a line when a line it read changes. A blank
/// line is tokenized without lookahead, because CodeMirror gives
/// `blank_line` no stream. When the mode is nested in another, as in
/// `@mode.multiplexing_mode`, and is handed the rest of a line or a line
/// cut short, it reads that part as a line of its own.
///
/// The mode does not indent and has no comment syntax of its own: pass
/// `like` to take the comment syntax and properties (such as `fold` and
/// `closeBrackets`) of a CodeMirror mode for the same language.
pub fn mode(
  tokenizer : @syntax.Tokenizer,
  name~ : String = "native",
  like? : @mode.Mode,
) -> @mode.Mode {
  let start_state = _ => {
    (
      {
        tokenizer,
        state: tokenizer.initial,
        line: None,
        last: 0,
        tokens: [],
        next: 0,
        offset: 0,
      } : LineReader)
    as &@mode.ModeState
  }
  match like {
    None => @mode.Mode::new(name, start_state)
    Some(like) =>
      @mode.Mode::new(
        name,
        start_state,
        line_comment?=like.line_comment,
        block_comment_start?=like.block_comment_start,
        block_comment_end?=like.block_comment_end,
        block_comment_lead?=like.block_comment_lead,
        block_comment_continue?=like.block_comment_continue,
        props=like.props.copy(),
      )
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
    mode(tokenizer, name~, like?)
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
  self.state = self.tokenizer.tokenize_line(
    stream.string[offset:],
    self.state,
    sink,
  )
  self.line = Some(stream.string)
  self.last = offset
  self.tokens = sink.take()
  self.next = 0
  self.offset = offset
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
  self.state = self.tokenizer.tokenize_line(
    "",
    self.state,
    @syntax.TokenSink::new(Repair),
  )
  self.line = None
  self.last = 0
  self.tokens = []
  self.next = 0
  None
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
