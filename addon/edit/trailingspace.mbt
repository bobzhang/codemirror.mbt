// Highlighting trailing whitespace (port of addon/edit/trailingspace.js).

///|
fn trailing_space_overlay() -> @mode.Mode {
  @mode.Mode::stateless("trailingspace", stream => {
    let l = stream.string.length()
    let mut i = l
    while i != 0 && space_re.matches(char_at(stream.string, i - 1)) {
      i -= 1
    }
    if i > stream.pos {
      stream.pos = i
      return None
    }
    stream.pos = l
    Some("trailingspace")
  })
}

///|
fn init {
  @core.define_option("showTrailingSpace", Json::boolean(false), handler=(
    cm,
    val,
    prev,
  ) => {
    let prev = json_truthy(prev)
    let val = json_truthy(Some(val))
    if prev && !val {
      cm.remove_overlay_named("trailingspace")
    } else if !prev && val {
      cm.add_overlay(trailing_space_overlay())
    }
  })
}
