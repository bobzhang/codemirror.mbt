// Highlighting matching XML/HTML tags (port of addon/edit/matchtags.js).

///|
priv struct TagsState {
  both_tags : Bool
  mut tag_hit : TextMarker?
  mut tag_other : TextMarker?
  mut failed_tag_match : Bool
  on_cursor : (Array[@core.EvArg]) -> Unit
  on_viewport : (Array[@core.EvArg]) -> Unit
}

///|
using @model {type TextMarker}

///|
let tags_key : String = "matchTags"

///|
fn tags_state(cm : Editor) -> TagsState? {
  match cm.state().ext().get(tags_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
fn clear_tags(st : TagsState) -> Unit {
  match st.tag_hit {
    Some(m) => m.clear()
    None => ()
  }
  match st.tag_other {
    Some(m) => m.clear()
    None => ()
  }
  st.tag_hit = None
  st.tag_other = None
}

///|
fn do_match_tags(cm : Editor) -> Unit {
  guard tags_state(cm) is Some(st) else { return }
  st.failed_tag_match = false
  cm.operation(() => {
    clear_tags(st)
    if cm.something_selected() {
      return
    }
    let cur = cm.get_cursor()
    let (vp_from, vp_to) = cm.get_viewport()
    let range : @fold.LineRange = {
      from_line: @cmp.minimum(vp_from, cur.line),
      to_line: @cmp.maximum(cur.line + 1, vp_to),
    }
    guard @fold.find_matching_tag(cm, cur, range~) is Some(m) else { return }
    let mark = (t : @fold.TagPos) => {
      cm.mark_text(
        t.from,
        t.to,
        options=@model.MarkOptions::new(class_name="CodeMirror-matchingtag"),
      )
    }
    if st.both_tags {
      let hit = match m.at {
        AtOpen => m.open
        AtClose => m.close
      }
      match hit {
        Some(h) => st.tag_hit = Some(mark(h))
        None => ()
      }
    }
    let other = match m.at {
      AtClose => m.open
      AtOpen => m.close
    }
    match other {
      Some(o) => st.tag_other = Some(mark(o))
      None => st.failed_tag_match = true
    }
  })
}

///|
/// Move the cursor to the tag matching the one at the cursor (the
/// `toMatchingTag` command).
pub fn to_matching_tag(cm : Editor) -> Unit {
  guard @fold.find_matching_tag(cm, cm.get_cursor()) is Some(found) else {
    return
  }
  let other = match found.at {
    AtClose => found.open
    AtOpen => found.close
  }
  match other {
    Some(o) => cm.extend_selection(o.to, other=o.from)
    None => ()
  }
}

///|
fn init {
  @core.define_command("toMatchingTag", cm => to_matching_tag(cm))
  @core.define_option("matchTags", Json::boolean(false), handler=(cm, val, old) => {
    if json_truthy(old) {
      match tags_state(cm) {
        Some(st) => {
          cm.off("cursorActivity", st.on_cursor)
          cm.off("viewportChange", st.on_viewport)
          clear_tags(st)
        }
        None => ()
      }
      cm.state().ext().remove(tags_key)
    }
    if json_truthy(Some(val)) {
      let st : TagsState = {
        both_tags: json_truthy(tag_option(val, "bothTags")),
        tag_hit: None,
        tag_other: None,
        failed_tag_match: false,
        on_cursor: cm.on("cursorActivity", _ => do_match_tags(cm)),
        on_viewport: cm.on("viewportChange", _ => {
          match tags_state(cm) {
            Some(st) if st.failed_tag_match => do_match_tags(cm)
            _ => ()
          }
        }),
      }
      cm.state().ext()[tags_key] = JsVal::wrap(st)
      do_match_tags(cm)
    }
  })
}
