// Overlay modes (port of addon/mode/overlay.js): run an overlay mode on top
// of a base mode, combining their styles.

///|
priv struct OverlayState {
  base_mode : Mode
  combine : Bool
  base : &ModeState
  overlay : &ModeState
  mut base_pos : Int32
  mut base_cur : String?
  mut overlay_pos : Int32
  mut overlay_cur : String?
  mut stream_seen : StringStream?
}

///|
impl ModeState for OverlayState with fn copy(self) {
  {
    ..self,
    base: self.base.copy(),
    overlay: self.overlay.copy(),
    base_cur: None,
    overlay_cur: None,
    stream_seen: None,
  }
}

///|
fn json_truthy(j : Json) -> Bool {
  match j {
    Null | False => false
    Number(n, ..) => n != 0.0 && !n.is_nan()
    String(s) => s != ""
    _ => true
  }
}

///|
impl ModeState for OverlayState with fn token(self, stream) {
  let state = self
  let seen = match state.stream_seen {
    Some(s) => physical_equal(s, stream)
    None => false
  }
  if !seen || @cmp.minimum(state.base_pos, state.overlay_pos) < stream.start {
    state.stream_seen = Some(stream)
    state.base_pos = stream.start
    state.overlay_pos = stream.start
  }
  if stream.start == state.base_pos {
    state.base_cur = state.base.token(stream)
    state.base_pos = stream.pos
  }
  if stream.start == state.overlay_pos {
    stream.pos = stream.start
    state.overlay_cur = state.overlay.token(stream)
    state.overlay_pos = stream.pos
  }
  stream.pos = @cmp.minimum(state.base_pos, state.overlay_pos)
  // state.overlay.combineTokens always takes precedence over combine,
  // unless set to null
  let combine_tokens = state.overlay.get("combineTokens")
  match state.overlay_cur {
    None => state.base_cur
    Some(o) =>
      match state.base_cur {
        Some(b) if json_truthy(combine_tokens) => Some(b + " " + o)
        Some(b) if state.combine && combine_tokens is Null => Some(b + " " + o)
        None if state.combine && combine_tokens is Null => Some("null " + o)
        _ => Some(o)
      }
  }
}

///|
impl ModeState for OverlayState with fn indent(self, text_after, line) {
  self.base.indent(text_after, line)
}

///|
impl ModeState for OverlayState with fn indent_decision(
  self,
  text_after,
  line,
  tab_size,
) {
  self.base.indent_decision(text_after, line, tab_size)
}

///|
impl ModeState for OverlayState with fn inner_mode(self) {
  Some((self.base_mode, self.base))
}

///|
impl ModeState for OverlayState with fn blank_line(self) {
  self.combine_blank(self.base.blank_line(), self.overlay.blank_line())
}

///|
impl ModeState for OverlayState with fn blank_line_in(self, stream) {
  Handled(
    self.combine_blank(
      blank_line_of(self.base, stream),
      blank_line_of(self.overlay, stream),
    ),
  )
}

///|
fn OverlayState::combine_blank(
  self : OverlayState,
  base_token : String?,
  overlay_token : String?,
) -> String? {
  match overlay_token {
    None => base_token
    Some(o) =>
      match base_token {
        Some(b) if self.combine => Some(b + " " + o)
        _ => Some(o)
      }
  }
}

///|
impl ModeState for OverlayState with fn get(self, key) {
  match key {
    "basePos" => Json::number(self.base_pos.to_double())
    "overlayPos" => Json::number(self.overlay_pos.to_double())
    _ => Json::null()
  }
}

///|
/// Combine a base mode with an overlay mode. When `combine` is true (or the
/// overlay state's `combineTokens` field is truthy), styles of both modes
/// are joined; otherwise the overlay's style wins where it has one.
pub fn overlay_mode(
  base : Mode,
  overlay : Mode,
  combine~ : Bool = false,
) -> Mode {
  Mode::new(
    base.name,
    _ => {
      let st : OverlayState = {
        base_mode: base,
        combine,
        base: start_state(base),
        overlay: start_state(overlay),
        base_pos: 0,
        base_cur: None,
        overlay_pos: 0,
        overlay_cur: None,
        stream_seen: None,
      }
      st
    },
    has_inner_mode=true,
    has_indent=base.has_indent,
    exact_indent=base.exact_indent,
    electric_chars?=base.electric_chars,
  )
}
