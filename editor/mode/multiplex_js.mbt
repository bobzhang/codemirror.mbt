// Multiplexing modes (port of addon/mode/multiplex.js): an outer mode with
// inner modes between open/close delimiters.

///|
/// A delimiter: a literal string or a regexp.
pub(all) enum Delim {
  Lit(String)
  Re(@js.RegExp)
}

///|
pub(all) struct InnerMode {
  open : Delim
  close : Delim?
  mode : Mode
  delim_style : String?
  inner_style : String?
  parse_delimiters : Bool
}

///|
#alias(new, pending_deprecated="Use `InnerMode(...)` instead")
pub fn InnerMode::InnerMode(
  open : Delim,
  close? : Delim,
  mode : Mode,
  delim_style? : String,
  inner_style? : String,
  parse_delimiters~ : Bool = false,
) -> InnerMode {
  { open, close, mode, delim_style, inner_style, parse_delimiters, }
}

///|
fn delim_index_of(
  string : String,
  pattern : Delim,
  from : Int32,
  return_end : Bool,
) -> Int32 {
  match pattern {
    Lit(p) => {
      let found = @js.str_index_of(string, p, from)
      if return_end && found > -1 {
        found + p.length()
      } else {
        found
      }
    }
    Re(r) => {
      let s = if from != 0 {
        @js.str_slice(string, from, string.length())
      } else {
        string
      }
      match r.exec(s) {
        Some(m) =>
          m.index + from + (if return_end { m.text().length() } else { 0 })
        None => -1
      }
    }
  }
}

///|
fn match_delim(stream : StringStream, d : Delim) -> Unit {
  match d {
    Lit(s) => ignore(stream.match_str(s))
    Re(r) => ignore(stream.match_re(r))
  }
}

///|
fn is_newline(d : Delim?) -> Bool {
  d is Some(Lit("\n"))
}

///|
/// Create a per-mode cache for clipping raw editor streams at embedded mode delimiters.
/// Consecutive callbacks with the same stream, visible text and boundary reuse
/// the same prefix. Weak keys release prefixes when the stream is collected.
pub extern "js" fn visible_prefix_cache() -> (StringStream, String, Int32) -> String =
  #|() => {
  #|  const byStream = new WeakMap()
  #|  return (stream, text, end) => {
  #|    const old = byStream.get(stream)
  #|    if (old && old.end === end && old.text === text) return old.prefix
  #|    const prefix = text.slice(0,end)
  #|    byStream.set(stream,{text,end,prefix})
  #|    return prefix
  #|  }
  #|}

///|
priv struct MultiplexState {
  visible_prefix : (StringStream, String, Int32) -> String
  outer_mode : Mode
  others : Array[InnerMode]
  outer : &ModeState
  mut inner_active : Int32?
  mut inner : &ModeState?
  mut starting_inner : Bool
}

///|
impl ModeState for MultiplexState with fn copy(self) {
  {
    ..self,
    outer: self.outer.copy(),
    inner: match (self.inner_active, self.inner) {
      (Some(_), Some(i)) => Some(i.copy())
      _ => None
    },
  }
}

///|
fn delim_token(style : String?, suffix : String) -> String? {
  match style {
    Some(s) if s != "" => Some(s + " " + s + suffix)
    _ => None
  }
}

///|
impl ModeState for MultiplexState with fn token(self, stream) {
  let state = self
  match state.inner_active {
    None => {
      let mut cut_off = -1
      let old_content = stream.string
      for i, other in state.others {
        let found = delim_index_of(old_content, other.open, stream.pos, false)
        if found == stream.pos {
          if !other.parse_delimiters {
            match_delim(stream, other.open)
          }
          state.starting_inner = other.parse_delimiters
          state.inner_active = Some(i)
          // Get the outer indent, making sure to handle CodeMirror.Pass
          let outer_indent = if state.outer_mode.has_indent {
            state.outer.indent("", "").unwrap_or(0)
          } else {
            0
          }
          state.inner = Some(start_state(other.mode, base=outer_indent))
          return delim_token(other.delim_style, "-open")
        } else if found != -1 && (cut_off == -1 || found < cut_off) {
          cut_off = found
        }
      }
      if cut_off != -1 {
        stream.string = (state.visible_prefix)(stream, old_content, cut_off)
      }
      let outer_token = state.outer.token(stream)
      if cut_off != -1 {
        stream.string = old_content
      }
      outer_token
    }
    Some(idx) => {
      let cur_inner = state.others[idx]
      let old_content = stream.string
      if cur_inner.close is None && stream.sol() {
        state.inner_active = None
        state.inner = None
        return ModeState::token(state, stream)
      }
      let found = match cur_inner.close {
        Some(close) if !state.starting_inner =>
          delim_index_of(
            old_content,
            close,
            stream.pos,
            cur_inner.parse_delimiters,
          )
        _ => -1
      }
      if found == stream.pos && !cur_inner.parse_delimiters {
        match cur_inner.close {
          Some(close) => match_delim(stream, close)
          None => ()
        }
        state.inner_active = None
        state.inner = None
        return delim_token(cur_inner.delim_style, "-close")
      }
      if found > -1 {
        stream.string = (state.visible_prefix)(stream, old_content, found)
      }
      let mut inner_token = state.inner.unwrap().token(stream)
      if found > -1 {
        stream.string = old_content
      } else if stream.pos > stream.start {
        state.starting_inner = false
      }
      if found == stream.pos && cur_inner.parse_delimiters {
        state.inner_active = None
        state.inner = None
      }
      match cur_inner.inner_style {
        Some(style) =>
          inner_token = match inner_token {
            Some(t) if t != "" => Some(t + " " + style)
            _ => Some(style)
          }
        None => ()
      }
      inner_token
    }
  }
}

///|
impl ModeState for MultiplexState with fn indent(self, text_after, line) {
  match (self.inner_active, self.inner) {
    (Some(i), Some(inner)) =>
      if self.others[i].mode.has_indent {
        inner.indent(text_after, line)
      } else {
        None
      }
    _ =>
      if self.outer_mode.has_indent {
        self.outer.indent(text_after, line)
      } else {
        None
      }
  }
}

///|
/// Routed as `indent` is.
impl ModeState for MultiplexState with fn indent_decision(
  self,
  text_after,
  line,
  tab_size,
) {
  match (self.inner_active, self.inner) {
    (Some(i), Some(inner)) =>
      if self.others[i].mode.has_indent {
        inner.indent_decision(text_after, line, tab_size)
      } else {
        Some(Pass)
      }
    _ =>
      if self.outer_mode.has_indent {
        self.outer.indent_decision(text_after, line, tab_size)
      } else {
        Some(Pass)
      }
  }
}

///|
impl ModeState for MultiplexState with fn blank_line(self) {
  self.blank(state => state.blank_line())
}

///|
impl ModeState for MultiplexState with fn blank_line_in(self, stream) {
  Handled(self.blank(state => blank_line_of(state, stream)))
}

///|
/// The blank-line handler, calling the active mode's with `call`.
fn MultiplexState::blank(
  self : MultiplexState,
  call : (&ModeState) -> String?,
) -> String? {
  let state = self
  let mode = match state.inner_active {
    Some(i) => state.others[i].mode
    None => state.outer_mode
  }
  match (state.inner_active, state.inner) {
    (Some(_), Some(inner)) => ignore(call(inner))
    _ => ignore(call(state.outer))
  }
  match state.inner_active {
    None =>
      for i, other in state.others {
        if other.open is Lit("\n") {
          state.inner_active = Some(i)
          state.inner = Some(
            start_state(
              other.mode,
              base=if mode.has_indent {
                state.outer.indent("", "").unwrap_or(0)
              } else {
                0
              },
            ),
          )
        }
      }
    Some(i) =>
      if is_newline(state.others[i].close) {
        state.inner_active = None
        state.inner = None
      }
  }
  None
}

///|
impl ModeState for MultiplexState with fn inner_mode(self) {
  match (self.inner_active, self.inner) {
    (Some(i), Some(inner)) => Some((self.others[i].mode, inner))
    _ => Some((self.outer_mode, self.outer))
  }
}

///|
/// Combine an outer mode with inner modes delimited by open/close patterns.
pub fn multiplexing_mode(outer : Mode, others : Array[InnerMode]) -> Mode {
  let visible_prefix = visible_prefix_cache()
  Mode::new(
    outer.name,
    _ => {
      let st : MultiplexState = {
        visible_prefix,
        outer_mode: outer,
        others,
        outer: start_state(outer),
        inner_active: None,
        inner: None,
        starting_inner: false,
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
    exact_indent=outer.exact_indent ||
      others.iter().any(o => o.mode.exact_indent),
    electric_chars?=outer.electric_chars,
  )
}
