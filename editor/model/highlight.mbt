// Syntax highlighting: running modes over lines, with the per-line caches
// (parse states and styles) and the frontiers that track them.

///|
pub(all) struct Overlay {
  mode : @mode.Mode
  spec_name : String?
  is_opaque : Bool
  priority : Int32
}

///|
pub fn Overlay::mode(self : Overlay) -> @mode.Mode {
  self.mode
}

///|
/// What highlighting needs from the editor that hosts the document: its
/// options, the mode generation (bumped to invalidate cached styles), its
/// overlays, and the visible lines, whose parse states are always cached.
pub(all) struct HighlightConfig {
  tab_size : Int32
  flatten_spans : Bool
  add_mode_class : Bool
  max_highlight_length : Int32
  mode_gen : Int32
  overlays : Array[Overlay]
  view_from : Int32
  view_to : Int32
}

///|
priv struct Context {
  mut state : &@mode.ModeState
  doc : Doc
  mut line : Int32
  mut max_look_ahead : Int32
  /// The furthest line ahead the mode asked for, found or not, relative to
  /// this line: what the exact query's checkpoints depend on.
  mut tried_ahead : Int32
  /// For the exact query: this line counted from the document's first, so
  /// that lookahead follows a renumbering by a callback mid-line.
  mut relative : Int32?
  mut base_tokens : LineStyles?
  mut base_token_pos : Int32
}

///|
impl @mode.LineOracle for Context with fn look_ahead(self, n) {
  if n > self.tried_ahead {
    self.tried_ahead = n
  }
  let at = match self.relative {
    Some(r) => self.doc.first + r
    None => self.line
  }
  let line = self.doc.get_line(at + n)
  if line is Some(_) && n > self.max_look_ahead {
    self.max_look_ahead = n
  }
  line
}

///|
impl @mode.LineOracle for Context with fn base_token(self, n) {
  guard self.base_tokens is Some(bt) else { return None }
  // base_token_pos indexes pairs.
  while self.base_token_pos < bt.ends.length() &&
        bt.ends[self.base_token_pos] <= n {
    self.base_token_pos += 1
  }
  if self.base_token_pos >= bt.ends.length() {
    return None
  }
  let ty = bt.styles[self.base_token_pos].map(strip_overlay_suffix)
  Some((ty, bt.ends[self.base_token_pos] - n))
}

///|
fn Context::new(
  doc : Doc,
  state : &@mode.ModeState,
  line : Int32,
  look_ahead~ : Int32 = 0,
  tried_ahead~ : Int32 = 0,
) -> Context {
  {
    state,
    doc,
    line,
    max_look_ahead: look_ahead,
    tried_ahead,
    relative: None,
    base_tokens: None,
    base_token_pos: 0,
  }
}

///|
fn Context::next_line(self : Context) -> Unit {
  self.line += 1
  self.relative = self.relative.map(r => r + 1)
  if self.max_look_ahead > 0 {
    self.max_look_ahead -= 1
  }
  if self.tried_ahead > 0 {
    self.tried_ahead -= 1
  }
}

///|
fn Context::from_saved(
  doc : Doc,
  saved : SavedContext,
  line : Int32,
) -> Context {
  Context::new(doc, saved.state.copy(), line, look_ahead=saved.look_ahead)
}

///|
fn Context::save(self : Context, copy~ : Bool = true) -> SavedContext {
  let state = if copy { self.state.copy() } else { self.state }
  {
    state,
    look_ahead: if self.max_look_ahead > 0 {
      self.max_look_ahead
    } else {
      0
    },
  }
}

///|
priv struct HighlightResult {
  styles : LineStyles
  classes : StyleClasses?
}

///|
/// Compute a style array (a mode generation followed by pairs of end
/// positions and style strings), used to highlight the tokens on the line.
fn highlight_line(
  doc : Doc,
  cfg : HighlightConfig,
  line : Line,
  context : Context,
  force_to_end~ : Bool = false,
) -> HighlightResult {
  let ends : Array[Int32] = []
  let styles : Array[String?] = []
  let line_classes : StyleClasses = { bg_class: None, text_class: None, }
  // Compute the base array of styles
  run_mode(
    cfg,
    line.text,
    doc.mode,
    context,
    (end, style) => {
      ends.push(end)
      styles.push(style)
    },
    line_classes,
    force_to_end,
  )
  let state = context.state
  let st : LineStyles = { mode_gen: cfg.mode_gen, ends, styles, }

  // Run overlays, adjust style array.
  for overlay in cfg.overlays {
    context.base_tokens = Some(st)
    let mut i = 0
    let mut at = 0
    context.state = (overlay.mode.start_state)(0)
    run_mode(
      cfg,
      line.text,
      overlay.mode,
      context,
      (end, style) => {
        let mut start = i
        // Ensure there's a token end at the current position, and that i
        // points at it
        while at < end {
          let i_end = ends[i]
          if i_end > end {
            ends.insert(i, end)
            styles.insert(i, styles[i])
            ends[i + 1] = i_end
          }
          i += 1
          at = imin(end, i_end)
        }
        guard style is Some(style) else { return }
        if overlay.is_opaque {
          for _ in start..<i {
            ends.remove(start) |> ignore
            styles.remove(start) |> ignore
          }
          ends.insert(start, end)
          styles.insert(start, Some("overlay " + style))
          i = start + 1
        } else {
          while start < i {
            let cur = styles[start]
            styles[start] = Some(
              (match cur {
                Some(c) if c != "" => c + " "
                _ => ""
              }) +
              "overlay " +
              style,
            )
            start += 1
          }
        }
      },
      line_classes,
      false,
    )
    context.state = state
    context.base_tokens = None
    context.base_token_pos = 0
  }
  {
    styles: st,
    classes: if line_classes.bg_class is Some(_) ||
      line_classes.text_class is Some(_) {
      Some(line_classes)
    } else {
      None
    },
  }
}

///|
pub fn get_line_styles(
  doc : Doc,
  cfg : HighlightConfig,
  line : Line,
  update_frontier : Int32?,
) -> LineStyles {
  let stale = match line.styles {
    None => true
    Some(s) => s.mode_gen != cfg.mode_gen
  }
  if stale {
    let context = get_context_before(doc, cfg, line_no_(line))
    let reset_state = if line.text.length() > cfg.max_highlight_length {
      Some(context.state.copy())
    } else {
      None
    }
    let result = highlight_line(doc, cfg, line, context)
    match reset_state {
      Some(r) => context.state = r
      None => ()
    }
    line.set_state_after(Some(context.save(copy=reset_state is None)))
    line.set_styles(Some(result.styles))
    match result.classes {
      Some(c) => line.set_style_classes(Some(c))
      None => line.set_style_classes(None)
    }
    if update_frontier == Some(doc.highlight_frontier) {
      doc.set_highlight_frontier(doc.highlight_frontier + 1)
      doc.set_mode_frontier(imax(doc.mode_frontier, doc.highlight_frontier))
    }
  }
  line.styles.unwrap()
}

///|
fn get_context_before(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
  precise~ : Bool = false,
) -> Context {
  if !doc.mode.has_state {
    return Context::new(doc, (doc.mode.start_state)(0), n)
  }
  let start = find_start_line(doc, cfg, n, precise)
  let saved = if start > doc.first {
    get_line(doc, start - 1).state_after
  } else {
    None
  }
  let context = match saved {
    Some(s) => Context::from_saved(doc, s, start)
    None => Context::new(doc, @mode.start_state(doc.mode), start)
  }
  doc.iter_range(start, n, line => {
    process_line(doc, cfg, line.text, context)
    let pos = context.line
    line.set_state_after(
      if pos == n - 1 ||
        pos % 5 == 0 ||
        (pos >= cfg.view_from && pos < cfg.view_to) {
        Some(context.save())
      } else {
        None
      },
    )
    context.next_line()
    false
  })
  if precise {
    doc.set_mode_frontier(context.line)
  }
  context
}

///|
/// Lightweight form of highlight -- proceed over this line and update state,
/// but don't save a style array.
fn process_line(
  doc : Doc,
  cfg : HighlightConfig,
  text : String,
  context : Context,
  start_at~ : Int32 = 0,
) -> Unit {
  let mode = doc.mode
  let stream = @mode.StringStream::new(
    text,
    tab_size=cfg.tab_size,
    oracle=context,
  )
  stream.start = start_at
  stream.pos = start_at
  if text == "" {
    ignore(call_blank_line(mode, context.state))
  }
  while !stream.eol() {
    ignore(read_token(mode, stream, context.state, None))
    stream.start = stream.pos
  }
  release_stream(stream)
}

///|
fn call_blank_line(mode : @mode.Mode, state : &@mode.ModeState) -> String? {
  match state.blank_line() {
    Some(s) => Some(s)
    None =>
      if mode.has_inner_mode {
        let (_, inner_state) = @mode.inner_mode(mode, state)
        if physical_equal(inner_state, state) {
          None
        } else {
          inner_state.blank_line()
        }
      } else {
        None
      }
  }
}

///|
fn read_token(
  mode : @mode.Mode,
  stream : @mode.StringStream,
  state : &@mode.ModeState,
  inner : Ref[@mode.Mode?]?,
) -> String? {
  for _ in 0..<10 {
    match inner {
      Some(r) => r.val = Some(@mode.inner_mode(mode, state).0)
      None => ()
    }
    let style = state.token(stream)
    if stream.pos > stream.start {
      return style
    }
  }
  abort("Mode " + mode.name + " failed to advance stream.")
}

///|
/// A token, as returned by `get_token_at` and `get_line_tokens`.
pub struct Token {
  start : Int32
  end : Int32
  string : String
  type_ : String?
  state : &@mode.ModeState
}

///|
pub fn Token::start(self : Token) -> Int32 {
  self.start
}

///|
pub fn Token::end(self : Token) -> Int32 {
  self.end
}

///|
pub fn Token::string(self : Token) -> String {
  self.string
}

///|
pub fn Token::type_(self : Token) -> String? {
  self.type_
}

///|
pub fn Token::state(self : Token) -> &@mode.ModeState {
  self.state
}

///|
/// The style of the token at `pos` (upstream's getTokenTypeAt): the style
/// of the span the position ends, or the line's first at its start, without
/// the overlay styles a mode's overlays add.
pub fn token_type_at(doc : Doc, cfg : HighlightConfig, pos : Pos) -> String? {
  let pos = clip_pos(doc, pos)
  let styles = get_line_styles(doc, cfg, get_line(doc, pos.line), None)
  let mut before = 0
  let mut after = styles.ends.length()
  let ch = pos.ch
  let mut ty : String? = None
  if ch == 0 {
    ty = if styles.styles.length() > 0 { styles.styles[0] } else { None }
  } else {
    while true {
      let mid = (before + after) >> 1
      if (if mid != 0 { styles.ends[mid - 1] } else { 0 }) >= ch {
        after = mid
      } else if styles.ends[mid] < ch {
        before = mid + 1
      } else {
        ty = styles.styles[mid]
        break
      }
    }
  }
  match ty {
    None => None
    Some(t) =>
      match t.find("overlay ") {
        None => Some(t)
        Some(0) => None
        Some(cut) => Some(t.unsafe_view(start=0, end=cut - 1).to_owned())
      }
  }
}

///|
pub fn take_token(
  doc : Doc,
  cfg : HighlightConfig,
  pos : Pos,
  precise : Bool,
) -> Token {
  let mode = doc.mode
  let pos = clip_pos(doc, pos)
  let line = get_line(doc, pos.line)
  let context = get_context_before(doc, cfg, pos.line, precise~)
  let stream = @mode.StringStream::new(
    line.text,
    tab_size=cfg.tab_size,
    oracle=context,
  )
  let mut style = None
  while stream.pos < pos.ch && !stream.eol() {
    stream.start = stream.pos
    style = read_token(mode, stream, context.state, None)
  }
  release_stream(stream)
  {
    start: stream.start,
    end: stream.pos,
    string: stream.current(),
    type_: style,
    state: context.state,
  }
}

///|
pub fn take_tokens(
  doc : Doc,
  cfg : HighlightConfig,
  line_n : Int32,
  precise : Bool,
) -> Array[Token] {
  let mode = doc.mode
  let pos = clip_pos(doc, Pos::new(line_n, 0))
  let line = get_line(doc, pos.line)
  let context = get_context_before(doc, cfg, pos.line, precise~)
  let stream = @mode.StringStream::new(
    line.text,
    tab_size=cfg.tab_size,
    oracle=context,
  )
  let tokens = []
  while !stream.eol() {
    stream.start = stream.pos
    let style = read_token(mode, stream, context.state, None)
    tokens.push({
      start: stream.start,
      end: stream.pos,
      string: stream.current(),
      type_: style,
      state: context.state.copy(),
    })
  }
  release_stream(stream)
  tokens
}

///|
fn extract_line_classes(ty : String?, output : StyleClasses) -> String? {
  guard ty is Some(t) else { return None }
  let mut ty = t
  while true {
    guard next_line_class(ty) is Some((start, end, is_bg, cls)) else { break }
    ty = js_slice(ty, 0, start) + js_slice(ty, end, ty.length())
    let cur = if is_bg { output.bg_class } else { output.text_class }
    let nw = match cur {
      None => cls
      Some(c) => if has_line_class(c, cls) { c } else { c + " " + cls }
    }
    if is_bg {
      output.bg_class = Some(nw)
    } else {
      output.text_class = Some(nw)
    }
  }
  Some(ty)
}

///|
/// Run the given mode's parser over a line, calling f for each token.
fn run_mode(
  cfg : HighlightConfig,
  text : String,
  mode : @mode.Mode,
  context : Context,
  f : (Int32, String?) -> Unit,
  line_classes : StyleClasses,
  force_to_end : Bool,
) -> Unit {
  let mut flatten_spans = match mode.flatten_spans {
    Some(b) => b
    None => cfg.flatten_spans
  }
  let mut cur_start = 0
  let mut cur_style : String? = None
  let stream = @mode.StringStream::new(
    text,
    tab_size=cfg.tab_size,
    oracle=context,
  )
  let inner : Ref[@mode.Mode?]? = if cfg.add_mode_class {
    Some({ val: None, })
  } else {
    None
  }
  if text == "" {
    ignore(
      extract_line_classes(call_blank_line(mode, context.state), line_classes),
    )
  }
  while !stream.eol() {
    let mut style = if stream.pos > cfg.max_highlight_length {
      flatten_spans = false
      if force_to_end {
        process_line(context.doc, cfg, text, context, start_at=stream.pos)
      }
      stream.pos = text.length()
      None
    } else {
      extract_line_classes(
        read_token(mode, stream, context.state, inner),
        line_classes,
      )
    }
    match inner {
      Some({ val: Some(m), }) => {
        let m_name = m.name
        if m_name != "" {
          style = Some(
            "m-" +
            (match style {
              Some(s) if s != "" => m_name + " " + s
              _ => m_name
            }),
          )
        }
      }
      _ => ()
    }
    if !flatten_spans || cur_style != style {
      while cur_start < stream.start {
        cur_start = imin(stream.start, cur_start + 5000)
        f(cur_start, cur_style)
      }
      cur_style = style
    }
    stream.start = stream.pos
  }
  while cur_start < stream.pos {
    // Webkit seems to refuse to render text nodes longer than 57444
    // characters, and returns inaccurate measurements in nodes starting
    // around 5000 chars.
    let pos = imin(stream.pos, cur_start + 5000)
    f(pos, cur_style)
    cur_start = pos
  }
  release_stream(stream)
}

///|
/// Finds the line to start with when starting a parse. Tries to find a line
/// with a stateAfter, so that it can start with a valid state. If that
/// fails, it returns the line with the smallest indentation.
fn find_start_line(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
  precise : Bool,
) -> Int32 {
  let lim = if precise {
    -1
  } else {
    n - (if doc.mode.has_inner_mode { 1000 } else { 100 })
  }
  let mut minline : Int32? = None
  let mut minindent = 0
  let mut search = n
  while search > lim {
    if search <= doc.first {
      return doc.first
    }
    let line = get_line(doc, search - 1)
    match line.state_after {
      Some(after) =>
        if !precise || search + after.look_ahead <= doc.mode_frontier {
          return search
        }
      None => ()
    }
    let indented = @mode.count_column(line.text, cfg.tab_size)
    if minline is None || minindent > indented {
      minline = Some(search - 1)
      minindent = indented
    }
    search -= 1
  }
  minline.unwrap_or(doc.first)
}

///|
pub fn retreat_frontier(doc : Doc, n : Int32) -> Unit {
  doc.set_mode_frontier(imin(doc.mode_frontier, n))
  if doc.highlight_frontier < n - 10 {
    return
  }
  let mut start = doc.first
  let mut line = n - 1
  while line > start {
    match get_line(doc, line).state_after {
      Some(saved) =>
        if saved.look_ahead == 0 || line + saved.look_ahead < n {
          start = line + 1
          break
        }
      None => ()
    }
    line -= 1
  }
  doc.set_highlight_frontier(imin(doc.highlight_frontier, start))
}

///|
/// Forget every line's cached parse state and styles and move both frontiers
/// back to the first line, as when the mode or its configuration changes.
/// Styles computed afterwards also need a new `HighlightConfig::mode_gen`.
pub fn Doc::reset_highlighting(self : Doc) -> Unit {
  self.iter_all(line => {
    line.set_state_after(None)
    line.exact_after = None
    line.set_styles(None)
    false
  })
  self.set_mode_frontier(self.first)
  self.set_highlight_frontier(self.first)
  self.exact.empty()
}

///|
/// The mode state before line `n`, as `getStateAfter(n - 1)` and smart
/// indentation use it.
pub fn state_before(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
  precise~ : Bool = false,
) -> &@mode.ModeState {
  get_context_before(doc, cfg, n, precise~).state
}
