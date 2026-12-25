///|
priv struct OverlayConf {
  github_spice : Bool
  code_depth : Ref[Int32]
}

///|
/// GitHub Flavored Markdown additions applied over a Markdown child.
struct Overlay {
  hostname : Ref[Hostname?]
  conf : OverlayConf
  mut code : Bool
  mut code_block : Bool
  mut ate_space : Bool
  /// null or true
  mut combine_tokens : Bool
}

///|
fn slug(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn sha(line : StringView, start : Int32) -> Int32? {
  let mut digit_seen = false
  let mut i = start
  while i < line.length() &&
        i - start < 40 &&
        line[i] is ('a'..<='f' | '0'..<='9') {
    if i - start < 7 && number(line[i]) {
      digit_seen = true
    }
    i += 1
  }
  if i - start >= 7 &&
    digit_seen &&
    !(line.get(i) is Some(c) && @lexer.ascii_word(c)) {
    Some(i)
  } else {
    None
  }
}

///|
fn issue(line : StringView, pos : Int32) -> Int32? {
  guard line.get(pos) == Some('#') else { return None }
  let end = @lexer.take_while_view(line, pos + 1, number)
  if end > pos + 1 && !(line.get(end) is Some(c) && @lexer.ascii_word(c)) {
    Some(end)
  } else {
    None
  }
}

///|
fn reference(line : StringView, pos : Int32) -> Int32? {
  let end = @lexer.take_while_view(line, pos, slug)
  let project = if end > pos && line.get(end) == Some('/') {
    end + 1
  } else {
    pos
  }
  let last = if project == pos {
    end
  } else {
    @lexer.take_while_view(line, project, slug)
  }
  if last > project &&
    line.get(last) == Some('@') &&
    sha(line, last + 1) is Some(hash) {
    return Some(hash)
  }
  if project != pos && sha(line, project) is Some(hash) {
    return Some(hash)
  }
  if sha(line, pos) is Some(hash) {
    return Some(hash)
  }
  issue(line, last)
}

///|
fn slice_at(line : StringView, offset : Int32) -> Int32 {
  if offset < 0 {
    (line.length() + offset).max(0)
  } else {
    offset.min(line.length())
  }
}

///|
fn Overlay::read(
  self : Overlay,
  line : StringView,
  pos : Int32,
  start : Int32,
  sol : Bool,
  reader_cache? : Ref[Hostname?],
) -> (Int32, String?) {
  let hostname = reader_cache.unwrap_or(self.hostname)
  self.combine_tokens = false
  let hint = match hostname.val {
    Some(saved) if !sol && pos == saved.next => Some(saved)
    _ => None
  }
  hostname.val = None
  let from = slice_at(line, pos)
  let ticks = if line.get(from) == Some('`') {
    @lexer.take_while_view(line, from + 1, c => c == '`') - from
  } else {
    0
  }
  if self.code_block {
    if ticks >= 3 {
      self.code_block = false
      return (pos + ticks, None)
    }
    return (line.length(), None)
  }
  if sol {
    self.code = false
  }
  if sol && ticks >= 3 {
    self.code_block = true
    return (line.length(), None)
  }
  if line.get(pos) == Some('`') {
    if !self.code {
      self.conf.code_depth.val = ticks
      self.code = true
    } else if ticks == self.conf.code_depth.val {
      self.code = false
    }
    return (pos + ticks, None)
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  if self.code {
    return (next, None)
  }
  let ws = if pos >= 0 {
    @lexer.take_while_view(line, pos, @tokenizer.is_space)
  } else {
    pos
  }
  if ws > pos {
    self.ate_space = true
    return (ws, None)
  }
  if sol || self.ate_space {
    self.ate_space = false
    if self.conf.github_spice && reference(line, from) is Some(end) {
      self.combine_tokens = true
      return (pos + (end - from), Some("link"))
    }
  }
  if url_end(line, from, hint, reader_cache is Some(_), hostname) is Some(end) {
    hostname.val = None
    let before = slice_at(line, start - 2)
    let stop = slice_at(line, start)
    let inline_link = stop - before == 2 &&
      line[before] == ']' &&
      line[before + 1] == '('
    let non_word = line.get(start - 1) is Some(c) && !@lexer.ascii_word(c)
    let consumed = pos + (end - from)
    if !inline_link && (start == 0 || non_word) {
      self.combine_tokens = true
      return (consumed, Some("link"))
    }
    // The original tests the prefix after stream.match has consumed the URL.
    return (
      if consumed < line.length() {
        consumed + 1
      } else {
        consumed
      },
      None,
    )
  }
  (next, None)
}

///|
pub fn markdown_options(base : Map[String, Json]) -> Map[String, Json] {
  let options : Map[String, Json] = {
    "taskLists": Json::boolean(true),
    "emoji": Json::boolean(true),
    "strikethrough": Json::boolean(true),
  }
  for key, value in base {
    options[key] = value
  }
  options
}

///|
struct State {
  markdown : @markdown.State
  overlay : Overlay
  mut current_reader : Ref[Int32?]?
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  options~ : Map[String, Json] = {},
  indent_unit~ : Int32 = 2,
  resolve_fence~ : (String) -> @markdown.FencedMode? = _ => None,
) -> State {
  let conf : OverlayConf = {
    github_spice: !(options.get("gitHubSpice") is Some(False)),
    code_depth: { val: 0, },
  }
  {
    current_reader: None,
    markdown: @markdown.State::new(
      options=markdown_options(options),
      indent_unit~,
      resolve_fence~,
    ),
    overlay: conf.state(),
  }
}

///|
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  self.markdown.indent(after, full_line?)
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  next_line? : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if @tokenizer.whitespace_end(line, 0) == line.length() {
    // A line-oriented custom fence observes blank content even when no
    // token is requested. The overlay contributes no style to whitespace.
    if !line.is_empty() {
      self.current_reader = None
    }
    let spans = self.markdown.tokenize_line(line, next_line?, tab_size~)
    if line.is_empty() {
      self.overlay.code = false
    } else {
      ignore(self.overlay.read(line[:], 0, 0, true))
    }
    return spans
  }
  let read = self.raw_line_reader(
    @tokenizer.Line::new(line, tab_size~),
    next_line?,
  )
  @lexer.spans_from_raw_tokens(line, read)
}

///|
pub fn tokenize(
  text : String,
  options~ : Map[String, Json] = {},
  resolve_fence~ : (String) -> @markdown.FencedMode? = _ => None,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(options~, resolve_fence~)
  let lines = @tokenizer.lines(text).collect()
  lines.mapi((i, line) => {
    state.tokenize_line(line, next_line?=lines.get(i + 1), tab_size~)
  })
}

///|
/// Read one raw GFM callback at fragment-relative UTF-16 positions. Both
/// Markdown and its overlay see the physical prefix through the visible end.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
  next_line? : String,
) -> (Int32, Int32) -> (Int32, String?) {
  let base = self.markdown.raw_line_reader(source, next_line?)
  // Each retained reader scans one immutable visible prefix. The editor
  // separately validates its cached run against a replaceable stream.string.
  let hostname : Ref[Hostname?] = { val: None, }
  let overlay = @lexer.absolute_line_reader(source, (line, offset) => {
    let origin = source.start + offset
    (start, _) => {
      self.overlay.read(
        line,
        start,
        start,
        start == origin,
        reader_cache=hostname,
      )
    }
  })
  let last_start : Ref[Int32?] = { val: None, }
  let mut base_pos = 0
  let mut overlay_pos = 0
  let mut base_style = None
  let mut overlay_token = (None, false)
  (start, pos) => {
    let resumed = match self.current_reader {
      Some(previous) => physical_equal(previous, last_start)
      None => false
    }
    if !resumed {
      // As in the editor overlay, switching streams invalidates both positions.
      self.current_reader = Some(last_start)
      base_pos = start
      overlay_pos = start
    } else if last_start.val == Some(start) {
      // A child can rewind before the current token and then retry it. The
      // other side has already advanced its own state for this interval.
      base_pos = base_pos.max(start)
      overlay_pos = overlay_pos.max(start)
    } else if base_pos.min(overlay_pos) < start {
      base_pos = start
      overlay_pos = start
    }
    last_start.val = Some(start)
    if start == base_pos {
      let (end, style) = base(start, pos)
      base_pos = end
      base_style = style
    }
    if start == overlay_pos {
      let (end, style) = overlay(start, start)
      overlay_pos = end
      overlay_token = (style, self.overlay.combine_tokens)
    }
    let style = match (base_style, overlay_token) {
      (Some(a), (Some(b), true)) => Some(a + " " + b)
      (_, (Some(b), _)) => Some(b)
      (a, (None, _)) => a
    }
    (base_pos.min(overlay_pos), style)
  }
}

///|
fn OverlayConf::state(self : OverlayConf) -> Overlay {
  {
    conf: self,
    code: false,
    code_block: false,
    ate_space: false,
    hostname: { val: None, },
    combine_tokens: false,
  }
}

///|
/// Start independent overlay states sharing the code fence depth for one editor mode.
pub fn overlay_mode(github_spice : Bool) -> () -> Overlay {
  let conf : OverlayConf = { github_spice, code_depth: { val: 0, }, }
  () => conf.state()
}

///|
pub fn Overlay::property(self : Overlay, key : String) -> Json {
  match key {
    "combineTokens" =>
      if self.combine_tokens {
        Json::boolean(true)
      } else {
        Json::null()
      }
    "code" => Json::boolean(self.code)
    "codeBlock" => Json::boolean(self.code_block)
    "ateSpace" => Json::boolean(self.ate_space)
    _ => Json::null()
  }
}

///|
pub fn Overlay::blank_line(self : Overlay) -> String? {
  self.hostname.val = None
  self.code = false
  None
}

///|
/// Keep the mode’s shared fence depth while clearing per-line URL hints.
pub fn Overlay::copy_for_editor(self : Overlay) -> Overlay {
  { ..self, hostname: { val: None, }, combine_tokens: false, }
}

///|
pub fn Overlay::read_raw(
  self : Overlay,
  text : StringView,
  pos : Int32,
  start : Int32,
  sol : Bool,
) -> (Int32, String?) {
  self.read(text, pos, start, sol)
}
