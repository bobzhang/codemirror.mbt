// Display addons (ports of addon/display/autorefresh.js,
// addon/display/fullscreen.js, addon/display/placeholder.js and
// addon/display/rulers.js).

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node, type Event}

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
fn[T] ext_get(cm : Editor, key : String) -> T? {
  match cm.state().ext().get(key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

// ---- autorefresh ----

///|
priv struct AutoRefresh {
  delay : Int32
  mut timeout : Int32?
  mut hurry : ((Event) -> Unit)?
}

///|
fn stop_listening(st : AutoRefresh) -> Unit {
  match st.timeout {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  match st.hurry {
    Some(h) => {
      @js.window().remove_event_listener("mouseup", h)
      @js.window().remove_event_listener("keyup", h)
    }
    None => ()
  }
}

///|
fn start_listening(cm : Editor, st : AutoRefresh) -> Unit {
  let check = Ref::Ref(fn() {  })
  check.val = () => {
    let wrapper = cm.display().wrapper
    if wrapper.offset_height() != 0.0 {
      stop_listening(st)
      if cm.display().last_wrap_height != wrapper.client_height() {
        cm.refresh()
      }
    } else {
      st.timeout = Some(@js.set_timeout(check.val, st.delay))
    }
  }
  st.timeout = Some(@js.set_timeout(check.val, st.delay))
  let hurry = (_ : Event) => {
    match st.timeout {
      Some(t) => @js.clear_timeout(t)
      None => ()
    }
    st.timeout = Some(@js.set_timeout(check.val, 50))
  }
  st.hurry = Some(hurry)
  @js.window().add_event_listener("mouseup", hurry)
  @js.window().add_event_listener("keyup", hurry)
}

///|
let auto_refresh_key : String = "autoRefresh"

// ---- fullscreen ----

///|
priv struct FullScreenRestore {
  scroll_top : Double
  scroll_left : Double
  width : String
  height : String
}

///|
let full_screen_key : String = "fullScreenRestore"

///|
extern "js" fn set_doc_overflow(v : String) -> Unit = "(v) => { document.documentElement.style.overflow = v }"

///|
let full_screen_re : @js.RegExp = @js.RegExp::new(
  "\\s*CodeMirror-fullscreen\\b",
)

///|
fn set_fullscreen(cm : Editor) -> Unit {
  let wrap = cm.get_wrapper_element()
  let restore : FullScreenRestore = {
    scroll_top: @js.window().page_y_offset(),
    scroll_left: @js.window().page_x_offset(),
    width: wrap.get_style("width"),
    height: wrap.get_style("height"),
  }
  cm.state().ext()[full_screen_key] = JsVal::wrap(restore)
  wrap.set_style("width", "")
  wrap.set_style("height", "auto")
  wrap.set_class_name(wrap.class_name() + " CodeMirror-fullscreen")
  set_doc_overflow("hidden")
  cm.refresh()
}

///|
fn set_normal(cm : Editor) -> Unit {
  let wrap = cm.get_wrapper_element()
  wrap.set_class_name(full_screen_re.replace(wrap.class_name(), ""))
  set_doc_overflow("")
  match (ext_get(cm, full_screen_key) : FullScreenRestore?) {
    Some(info) => {
      wrap.set_style("width", info.width)
      wrap.set_style("height", info.height)
      @js.window().scroll_to(info.scroll_left, info.scroll_top)
    }
    None => ()
  }
  cm.refresh()
}

// ---- placeholder ----

///|
priv struct PlaceholderState {
  mut elt : Node?
  handlers : Array[(String, (Array[@core.EvArg]) -> Unit)]
  compose : (Event) -> Unit
}

///|
let placeholder_key : String = "placeholder"

///|
fn clear_placeholder(st : PlaceholderState) -> Unit {
  match st.elt {
    Some(e) => {
      match e.parent_node() {
        Some(p) => ignore(p.remove_child(e))
        None => ()
      }
      st.elt = None
    }
    None => ()
  }
}

///|
fn set_placeholder(cm : Editor, st : PlaceholderState) -> Unit {
  clear_placeholder(st)
  let doc = @js.document()
  let elt = @js.create_element(doc, "pre")
  st.elt = Some(elt)
  elt.set_css_text("height: 0; overflow: visible")
  elt.set_style(
    "direction",
    match cm.get_option("direction") {
      String(s) => s
      _ => ""
    },
  )
  elt.set_class_name("CodeMirror-placeholder CodeMirror-line-like")
  let content = match cm.get_option("placeholder") {
    String(s) => @js.create_text_node(doc, s)
    v =>
      match @mode.foreign_value(v) {
        Some(n) => Node::from_jsval(n)
        None => @js.create_text_node(doc, v.stringify())
      }
  }
  ignore(elt.append_child(content))
  let line_space = cm.display().line_space
  match line_space.first_child() {
    Some(f) => ignore(line_space.insert_before(elt, f))
    None => ignore(line_space.append_child(elt))
  }
}

///|
fn is_empty(cm : Editor) -> Bool {
  cm.get_doc().line_count() == 1 && cm.get_line(0) == Some("")
}

///|
let empty_class_re : @js.RegExp = @js.RegExp::new(" CodeMirror-empty")

///|
extern "js" fn str_replace_first(s : String, sub : String) -> String = "(s, sub) => s.replace(sub, '')"

///|
fn placeholder_on_change(cm : Editor, st : PlaceholderState) -> Unit {
  let wrapper = cm.get_wrapper_element()
  let empty = is_empty(cm)
  wrapper.set_class_name(
    str_replace_first(wrapper.class_name(), " CodeMirror-empty") +
    (if empty { " CodeMirror-empty" } else { "" }),
  )
  if empty {
    set_placeholder(cm, st)
  } else {
    clear_placeholder(st)
  }
}

///|
let non_zwsp_re : @js.RegExp = @js.RegExp::new("[^\\u200b]")

///|
fn placeholder_on_composition(cm : Editor, st : PlaceholderState) -> Unit {
  ignore(
    @js.set_timeout(
      () => {
        let mut empty = false
        if cm.get_doc().line_count() == 1 {
          let input = cm.get_input_field()
          empty = if input.node_name() == "TEXTAREA" {
            cm.get_line(0).unwrap_or("").length() == 0
          } else {
            match input.query_selector(".CodeMirror-line") {
              Some(l) => !non_zwsp_re.matches(l.text_content())
              None => false
            }
          }
        }
        if empty {
          set_placeholder(cm, st)
        } else {
          clear_placeholder(st)
        }
      },
      20,
    ),
  )
}

// ---- rulers ----

///|
priv struct RulerState {
  div : Node
  handler : (Array[@core.EvArg]) -> Unit
}

///|
let rulers_key : String = "rulerDiv"

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
fn json_str(j : Json?) -> String? {
  match j {
    Some(String(s)) if s != "" => Some(s)
    Some(Number(n, ..)) if n != 0.0 => Some(num_str(n))
    _ => None
  }
}

///|
fn draw_rulers(cm : Editor, div : Node) -> Unit {
  div.set_text_content("")
  let val = match cm.get_option("rulers") {
    Array(a) => a
    _ => []
  }
  let cw = cm.default_char_width()
  let left = cm.char_coords(Pos::new(cm.first_line(), 0), mode="div").left()
  div.set_style(
    "minHeight",
    num_str(cm.display().scroller.offset_height() + 30.0) + "px",
  )
  for conf in val {
    let elt = @js.create_element(@js.document(), "div")
    elt.set_class_name("CodeMirror-ruler")
    let col = match conf {
      Number(n, ..) => n
      Object(o) => {
        match json_str(o.get("className")) {
          Some(c) => elt.set_class_name(elt.class_name() + " " + c)
          None => ()
        }
        match json_str(o.get("color")) {
          Some(c) => elt.set_style("borderColor", c)
          None => ()
        }
        match json_str(o.get("lineStyle")) {
          Some(c) => elt.set_style("borderLeftStyle", c)
          None => ()
        }
        match json_str(o.get("width")) {
          Some(c) => elt.set_style("borderLeftWidth", c)
          None => ()
        }
        match o.get("column") {
          Some(Number(n, ..)) => n
          _ => @double.not_a_number
        }
      }
      _ => @double.not_a_number
    }
    elt.set_style("left", num_str(left + col * cw) + "px")
    ignore(div.append_child(elt))
  }
}

///|
fn init {
  @core.define_option("autoRefresh", Json::boolean(false), handler=(cm, val, _) => {
    match (ext_get(cm, auto_refresh_key) : AutoRefresh?) {
      Some(st) => {
        stop_listening(st)
        cm.state().ext().remove(auto_refresh_key)
      }
      None => ()
    }
    if json_truthy(Some(val)) && cm.display().wrapper.offset_height() == 0.0 {
      let delay = match val {
        Object(o) =>
          match o.get("delay") {
            Some(Number(n, ..)) if n != 0.0 => n.to_int()
            _ => 250
          }
        _ => 250
      }
      let st : AutoRefresh = { delay, timeout: None, hurry: None, }
      cm.state().ext()[auto_refresh_key] = JsVal::wrap(st)
      start_listening(cm, st)
    }
  })
  @core.define_option("fullScreen", Json::boolean(false), handler=(cm, val, old) => {
    if json_truthy(old) == json_truthy(Some(val)) {
      return
    }
    if json_truthy(Some(val)) {
      set_fullscreen(cm)
    } else {
      set_normal(cm)
    }
  })
  @core.define_option("placeholder", Json::string(""), handler=(cm, val, old) => {
    let prev = json_truthy(old)
    let on = json_truthy(Some(val))
    if on && !prev {
      let holder : Ref[PlaceholderState?] = { val: None, }
      let with_st = (f : (PlaceholderState) -> Unit) => {
        (_ : Array[@core.EvArg]) => {
          match holder.val {
            Some(st) => f(st)
            None => ()
          }
        }
      }
      let st : PlaceholderState = {
        elt: None,
        handlers: [
          (
            "blur",
            cm.on(
              "blur",
              with_st(st => if is_empty(cm) { set_placeholder(cm, st) }),
            ),
          ),
          (
            "change",
            cm.on("change", with_st(st => placeholder_on_change(cm, st))),
          ),
          (
            "swapDoc",
            cm.on("swapDoc", with_st(st => placeholder_on_change(cm, st))),
          ),
        ],
        compose: _ => {
          match holder.val {
            Some(st) => placeholder_on_composition(cm, st)
            None => ()
          }
        },
      }
      holder.val = Some(st)
      cm.state().ext()[placeholder_key] = JsVal::wrap(st)
      cm.get_input_field().add_event_listener("compositionupdate", st.compose)
      placeholder_on_change(cm, st)
    } else if !on && prev {
      match (ext_get(cm, placeholder_key) : PlaceholderState?) {
        Some(st) => {
          for h in st.handlers {
            cm.off(h.0, h.1)
          }
          cm
          .get_input_field()
          .remove_event_listener("compositionupdate", st.compose)
          clear_placeholder(st)
          cm.state().ext().remove(placeholder_key)
        }
        None => ()
      }
      let wrapper = cm.get_wrapper_element()
      wrapper.set_class_name(
        str_replace_first(wrapper.class_name(), " CodeMirror-empty"),
      )
    }
    if on && !cm.has_focus() {
      match (ext_get(cm, placeholder_key) : PlaceholderState?) {
        Some(st) => if is_empty(cm) { set_placeholder(cm, st) }
        None => ()
      }
    }
  })
  @core.define_option("rulers", Json::boolean(false), handler=(cm, val, _) => {
    match (ext_get(cm, rulers_key) : RulerState?) {
      Some(st) => {
        match st.div.parent_node() {
          Some(p) => ignore(p.remove_child(st.div))
          None => ()
        }
        cm.off("refresh", st.handler)
        cm.state().ext().remove(rulers_key)
      }
      None => ()
    }
    match val {
      Array(a) if a.length() > 0 => {
        let line_space = cm.display().line_space
        let div = @js.create_element(@js.document(), "div")
        match line_space.parent_node() {
          Some(p) => ignore(p.insert_before(div, line_space))
          None => ()
        }
        div.set_class_name("CodeMirror-rulers")
        draw_rulers(cm, div)
        let st : RulerState = {
          div,
          handler: cm.on("refresh", _ => draw_rulers(cm, div)),
        }
        cm.state().ext()[rulers_key] = JsVal::wrap(st)
      }
      _ => ()
    }
  })
}
