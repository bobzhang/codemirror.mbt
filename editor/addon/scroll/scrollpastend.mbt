// Scrolling past the end of the document (port of
// addon/scroll/scrollpastend.js).

///|
priv struct PastEnd {
  mut padding : String?
  mut on_change : (Array[@core.EvArg]) -> Unit
  mut on_refresh : (Array[@core.EvArg]) -> Unit
}

///|
let past_end_key : String = "scrollPastEndPadding"

///|
fn past_end_state(cm : Editor) -> PastEnd? {
  match cm.state().ext().get(past_end_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
/// `cm.setSize()` (through the JS method, which addons may override).
fn refresh_size(cm : Editor) -> Unit {
  let w = @jsapi.editor_to_js(cm)
  if w.is_nullish() {
    cm.set_size()
  } else {
    ignore(call_method0(w.get("setSize"), w))
  }
}

///|
extern "js" fn call_method0(f : JsVal, this_ : JsVal) -> JsVal = "(f, t) => f.call(t)"

///|
fn update_bottom_margin(cm : Editor, st : PastEnd) -> Unit {
  let mut padding = ""
  if cm.get_doc().line_count() > 1 {
    let total_h = cm.display().scroller.client_height() - 30.0
    let last_line_h = cm.get_line_handle(cm.last_line()).unwrap().height()
    padding = num_str(total_h - last_line_h) + "px"
  }
  if st.padding != Some(padding) {
    st.padding = Some(padding)
    match cm.display().line_space.parent_node() {
      Some(p) => p.set_style("paddingBottom", padding)
      None => ()
    }
    cm.off("refresh", st.on_refresh)
    refresh_size(cm)
    st.on_refresh = cm.on("refresh", _ => update_bottom_margin(cm, st))
  }
}

///|
fn init {
  @core.define_option("scrollPastEnd", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    if json_truthy(old.unwrap_or(Json::null())) {
      match past_end_state(cm) {
        Some(st) => {
          cm.off("change", st.on_change)
          cm.off("refresh", st.on_refresh)
        }
        None => ()
      }
      match cm.display().line_space.parent_node() {
        Some(p) => p.set_style("paddingBottom", "")
        None => ()
      }
      cm.state().ext().remove(past_end_key)
    }
    if json_truthy(val) {
      let st : PastEnd = {
        padding: None,
        on_change: _ => (),
        on_refresh: _ => (),
      }
      cm.state().ext()[past_end_key] = JsVal::wrap(st)
      st.on_change = cm.on("change", args => {
        match args.get(1) {
          Some(Change(change)) =>
            if @model.change_end(change).line == cm.last_line() {
              update_bottom_margin(cm, st)
            }
          _ => ()
        }
      })
      st.on_refresh = cm.on("refresh", _ => update_bottom_margin(cm, st))
      update_bottom_margin(cm, st)
    }
  })
}
