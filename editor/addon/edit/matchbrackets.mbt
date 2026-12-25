// Highlighting matching brackets (port of addon/edit/matchbrackets.js).

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
using @js {type RegExp, type JsVal}

///|
fn matching(ch : String) -> String? {
  match ch {
    "(" => Some(")>")
    ")" => Some("(<")
    "[" => Some("]>")
    "]" => Some("[<")
    "{" => Some("}>")
    "}" => Some("{<")
    "<" => Some(">>")
    ">" => Some("<<")
    _ => None
  }
}

///|
/// Configuration of bracket matching (the `matchBrackets` option's value).
pub struct BracketConfig {
  /// Which brackets to consider (default `/[(){}[\]]/`).
  bracket_regex : RegExp?
  /// Only match brackets after the cursor (default: when the editor shows a
  /// fat cursor, as in vim's normal mode).
  after_cursor : Bool?
  /// Only match brackets that the cursor is right before (forward) or after.
  strict : Bool
  max_scan_line_length : Int32?
  max_scan_lines : Int32?
  highlight_non_matching : Bool
  max_highlight_line_length : Int32?
}

///|
#alias(new, pending_deprecated="Use `BracketConfig(...)` instead")
pub fn BracketConfig::BracketConfig(
  bracket_regex? : RegExp,
  after_cursor? : Bool,
  strict~ : Bool = false,
  max_scan_line_length? : Int32,
  max_scan_lines? : Int32,
  highlight_non_matching~ : Bool = true,
  max_highlight_line_length? : Int32,
) -> BracketConfig {
  {
    bracket_regex,
    after_cursor,
    strict,
    max_scan_line_length,
    max_scan_lines,
    highlight_non_matching,
    max_highlight_line_length,
  }
}

///|
let default_bracket_re : RegExp = RegExp::new("[(){}[\\]]")

///|
fn bracket_regex(config : BracketConfig?) -> RegExp {
  match config {
    Some({ bracket_regex: Some(re), .. }) => re
    _ => default_bracket_re
  }
}

///|
let fat_cursor_re : RegExp = RegExp::new("(^| )cm-fat-cursor($| )")

///|
fn char_at(s : String, i : Int32) -> String {
  @js.str_char_at(s, i)
}

///|
/// A bracket match: the bracket at `from`, its partner at `to` (if found),
/// whether they match, and the scan direction.
pub struct BracketMatch {
  from : Pos
  to : Pos?
  is_match : Bool
  forward : Bool
}

///|
/// The result of scanning for a bracket.
pub(all) enum BracketScan {
  Found(Pos, String)
  /// No bracket up to the document's edge.
  NotFound
  /// Gave up after the configured number of lines.
  GaveUp
}

///|
/// Which token style brackets must have to count.
pub(all) enum StyleFilter {
  AnyStyle
  /// The token type (`None` for unstyled text).
  WithStyle(String?)
}

///|
/// Find the bracket matching the one at (or, for closing brackets, before)
/// `where`.
pub fn find_matching_bracket(
  cm : Editor,
  where_ : Pos,
  config? : BracketConfig,
) -> BracketMatch? {
  let text = cm.get_line(where_.line).unwrap_or("")
  let mut pos = where_.ch - 1
  let after_cursor = match config {
    Some({ after_cursor: Some(a), .. }) => a
    _ => fat_cursor_re.matches(cm.get_wrapper_element().class_name())
  }
  let re = bracket_regex(config)
  // A cursor is defined as between two characters, but in vim command mode
  // (i.e. not insert mode), the cursor is visually represented as a
  // highlighted box on top of the 2nd character. Otherwise, we allow
  // matches from before or after the cursor.
  let before = if !after_cursor && pos >= 0 && re.matches(char_at(text, pos)) {
    matching(char_at(text, pos))
  } else {
    None
  }
  let m = match before {
    Some(m) => m
    None => {
      if !re.matches(char_at(text, pos + 1)) {
        return None
      }
      pos += 1
      match matching(char_at(text, pos)) {
        Some(m) => m
        None => return None
      }
    }
  }
  let dir = if char_at(m, 1) == ">" { 1 } else { -1 }
  match config {
    Some({ strict: true, .. }) =>
      if (dir > 0) != (pos == where_.ch) {
        return None
      }
    _ => ()
  }
  let style = cm.get_token_type_at(Pos::new(where_.line, pos + 1))
  let found = scan_for_bracket(
    cm,
    Pos::new(where_.line, pos + (if dir > 0 { 1 } else { 0 })),
    dir,
    WithStyle(style),
    config?,
  )
  match found {
    GaveUp => None
    NotFound =>
      Some({
        from: Pos::new(where_.line, pos),
        to: None,
        is_match: false,
        forward: dir > 0,
      })
    Found(p, ch) =>
      Some({
        from: Pos::new(where_.line, pos),
        to: Some(p),
        is_match: ch == char_at(m, 0),
        forward: dir > 0,
      })
  }
}

///|
/// Scan from `where` in direction `dir` (1 or -1) for an unmatched bracket.
/// If `where` is on an open bracket, that bracket is ignored.
pub fn scan_for_bracket(
  cm : Editor,
  where_ : Pos,
  dir : Int32,
  style : StyleFilter,
  config? : BracketConfig,
) -> BracketScan {
  let max_scan_len = match config {
    Some({ max_scan_line_length: Some(n), .. }) if n != 0 => n
    _ => 10000
  }
  let max_scan_lines = match config {
    Some({ max_scan_lines: Some(n), .. }) if n != 0 => n
    _ => 1000
  }
  let stack = []
  let re = bracket_regex(config)
  let line_end = if dir > 0 {
    @cmp.minimum(where_.line + max_scan_lines, cm.last_line() + 1)
  } else {
    @cmp.maximum(cm.first_line() - 1, where_.line - max_scan_lines)
  }
  let mut line_no = where_.line
  while line_no != line_end {
    let line = cm.get_line(line_no).unwrap_or("")
    if line == "" || line.length() > max_scan_len {
      line_no += dir
      continue
    }
    let mut pos = if dir > 0 { 0 } else { line.length() - 1 }
    let end = if dir > 0 { line.length() } else { -1 }
    if line_no == where_.line {
      pos = where_.ch - (if dir < 0 { 1 } else { 0 })
    }
    while pos != end {
      let ch = char_at(line, pos)
      if re.matches(ch) &&
        (match style {
          AnyStyle => true
          WithStyle(s) =>
            cm.get_token_type_at(Pos::new(line_no, pos + 1)).unwrap_or("") ==
            s.unwrap_or("")
        }) {
        match matching(ch) {
          Some(m) if (char_at(m, 1) == ">") == (dir > 0) => stack.push(ch)
          _ =>
            if stack.length() == 0 {
              return Found(Pos::new(line_no, pos), ch)
            } else {
              ignore(stack.pop())
            }
        }
      }
      pos += dir
    }
    line_no += dir
  }
  if line_no - dir == (if dir > 0 { cm.last_line() } else { cm.first_line() }) {
    NotFound
  } else {
    GaveUp
  }
}

///|
priv struct MatchState {
  config : BracketConfig
  mut currently_highlighted : (() -> Unit)?
  on_cursor : (Array[@core.EvArg]) -> Unit
  on_focus : (Array[@core.EvArg]) -> Unit
  on_blur : (Array[@core.EvArg]) -> Unit
}

///|
let state_key : String = "matchBrackets"

///|
fn get_state(cm : Editor) -> MatchState? {
  match cm.state().ext().get(state_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
/// Highlight the brackets matching those at the cursors. With `autoclear`,
/// the highlight is removed after 800ms; otherwise a function removing it
/// is returned.
pub fn match_brackets(
  cm : Editor,
  autoclear : Bool,
  config? : BracketConfig,
) -> (() -> Unit)? {
  // Disable brace matching in long lines, since it'll cause hugely slow
  // updates
  let max_highlight_len = match get_state(cm) {
    Some({ config: { max_highlight_line_length: Some(n), .. }, .. }) if n != 0 =>
      n
    _ => 1000
  }
  let highlight_non_matching = match config {
    Some(c) => c.highlight_non_matching
    None => true
  }
  let marks = []
  for range in cm.list_selections() {
    if !range.empty() {
      continue
    }
    guard find_matching_bracket(cm, range.head(), config?) is Some(m) else {
      continue
    }
    if (m.is_match || highlight_non_matching) &&
      cm.get_line(m.from.line).unwrap_or("").length() <= max_highlight_len {
      let style = if m.is_match {
        "CodeMirror-matchingbracket"
      } else {
        "CodeMirror-nonmatchingbracket"
      }
      marks.push(
        cm.mark_text(
          m.from,
          Pos::new(m.from.line, m.from.ch + 1),
          options=@model.MarkOptions::new(class_name=style),
        ),
      )
      match m.to {
        Some(to) if cm.get_line(to.line).unwrap_or("").length() <=
          max_highlight_len =>
          marks.push(
            cm.mark_text(
              to,
              Pos::new(to.line, to.ch + 1),
              options=@model.MarkOptions::new(class_name=style),
            ),
          )
        _ => ()
      }
    }
  }
  if marks.length() == 0 {
    return None
  }
  let clear = () => {
    cm.operation(() => {
      for m in marks {
        m.clear()
      }
    })
  }
  if autoclear {
    ignore(@js.set_timeout(clear, 800))
    None
  } else {
    Some(clear)
  }
}

///|
fn do_match_brackets(cm : Editor) -> Unit {
  cm.operation(() => {
    guard get_state(cm) is Some(st) else { return }
    match st.currently_highlighted {
      Some(f) => {
        f()
        st.currently_highlighted = None
      }
      None => ()
    }
    st.currently_highlighted = match_brackets(cm, false, config=st.config)
  })
}

///|
fn clear_highlighted(cm : Editor) -> Unit {
  match get_state(cm) {
    Some({ currently_highlighted: Some(f), .. } as st) => {
      f()
      st.currently_highlighted = None
    }
    _ => ()
  }
}

///|
fn json_int(j : Json?) -> Int32? {
  match j {
    Some(Number(n, ..)) => Some(n.to_int())
    _ => None
  }
}

///|
fn json_truthy(j : Json?) -> Bool {
  match j {
    None | Some(Null | False) => false
    Some(Number(n, ..)) => n != 0.0
    Some(String(s)) => s != ""
    _ => true
  }
}

///|
fn regexp_of_json(j : Json?) -> RegExp? {
  match j {
    Some(String(s)) => Some(RegExp::new(s))
    Some(v) =>
      match @mode.foreign_value(v) {
        Some(r) => Some(RegExp::from_jsval(r))
        None => None
      }
    None => None
  }
}

///|
/// Bracket configuration from an option value (`true` or an object).
pub fn bracket_config_of_json(j : Json) -> BracketConfig {
  match j {
    Object(o) =>
      {
        bracket_regex: regexp_of_json(o.get("bracketRegex")),
        after_cursor: match o.get("afterCursor") {
          None | Some(Null) => None
          v => Some(json_truthy(v))
        },
        strict: json_truthy(o.get("strict")),
        max_scan_line_length: json_int(o.get("maxScanLineLength")),
        max_scan_lines: json_int(o.get("maxScanLines")),
        highlight_non_matching: !(o.get("highlightNonMatching") is Some(False)),
        max_highlight_line_length: json_int(o.get("maxHighlightLineLength")),
      }
    _ => BracketConfig::new()
  }
}

///|
fn init {
  @core.define_option("matchBrackets", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    if json_truthy(old) {
      match get_state(cm) {
        Some(st) => {
          cm.off("cursorActivity", st.on_cursor)
          cm.off("focus", st.on_focus)
          cm.off("blur", st.on_blur)
        }
        None => ()
      }
      clear_highlighted(cm)
    }
    if json_truthy(Some(val)) {
      let on_cursor = cm.on("cursorActivity", _ => do_match_brackets(cm))
      let on_focus = cm.on("focus", _ => do_match_brackets(cm))
      let on_blur = cm.on("blur", _ => clear_highlighted(cm))
      let st : MatchState = {
        config: bracket_config_of_json(val),
        currently_highlighted: None,
        on_cursor,
        on_focus,
        on_blur,
      }
      cm.state().ext()[state_key] = JsVal::wrap(st)
    }
  })
}
