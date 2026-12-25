// Panels above and below the editor (port of addon/display/panel.js).

///|
/// A panel added with `add_panel`.
pub struct Panel {
  cm : Editor
  node : Node
  options : PanelOptions
  mut height : Double
  mut cleared : Bool
}

///|
pub struct PanelOptions {
  /// "top" (default), "after-top", "before-bottom" or "bottom".
  position : String?
  after : Panel?
  before : Panel?
  replace : Panel?
  height : Double?
  stable : Bool
}

///|
#alias(new, pending_deprecated="Use `PanelOptions(...)` instead")
pub fn PanelOptions::PanelOptions(
  position? : String,
  after? : Panel,
  before? : Panel,
  replace? : Panel,
  height? : Double,
  stable~ : Bool = false,
) -> PanelOptions {
  { position, after, before, replace, height, stable, }
}

///|
priv struct PanelsInfo {
  /// The height last given to `setSize` (a JS value, like the original's).
  mut set_height : JsVal
  panels : Array[Panel]
  wrapper : Node
  mut height : Double
}

///|
let panels_key : String = "panels"

///|
fn panels_info(cm : Editor) -> PanelsInfo? {
  ext_get(cm, panels_key)
}

///|
extern "js" fn computed_height(n : Node) -> Double =
  #|(n) => { var style = window.getComputedStyle ? window.getComputedStyle(n) : n.currentStyle; return parseInt(style.height) }

///|
extern "js" fn style_height(n : Node) -> JsVal = "(n) => n.style.height"

///|
extern "js" fn set_style_height(n : Node, v : JsVal) -> Unit = "(n, v) => { n.style.height = v }"

///|
extern "js" fn px_number(v : JsVal) -> JsVal =
  #|(v) => { var px = /^(\d+\.?\d*)px$/.exec(v); return px ? Number(px[1]) : null }

///|
/// The editor's own `setSize` (bypassing the panels' override).
fn raw_set_size(cm : Editor, width : JsVal, height : JsVal) -> Unit {
  let w = @jsapi.editor_to_js(cm)
  if w.is_nullish() {
    cm.set_size(
      width?=if width.is_nullish() { None } else { Some(css_size(width)) },
      height?=if height.is_nullish() { None } else { Some(css_size(height)) },
    )
  } else {
    let proto = w.get("constructor").get("prototype").get("setSize")
    ignore(method_call_js(proto, w, @jsapi.js_array_of([width, height])))
  }
}

///|
extern "js" fn method_call_js(f : JsVal, this_ : JsVal, args : JsVal) -> JsVal = "(f, t, a) => f.apply(t, a)"

///|
fn css_size(v : JsVal) -> String {
  if v.is_number() {
    num_str(v.as_double()) + "px"
  } else {
    v.as_string()
  }
}

///|
/// `setSize` while panels are shown: the editor gets the height minus the
/// panels' heights.
fn panels_set_size(
  cm : Editor,
  info : PanelsInfo,
  width : JsVal,
  new_height : JsVal,
) -> Unit {
  let mut new_height = if new_height.truthy() {
    new_height
  } else {
    JsVal::from_double(info.wrapper.offset_height())
  }
  info.set_height = new_height
  if !new_height.is_number() {
    let px = px_number(new_height)
    if !px.is_nullish() {
      new_height = px
    } else {
      set_style_height(info.wrapper, new_height)
      new_height = JsVal::from_double(info.wrapper.offset_height())
    }
  }
  let mut panels_height = 0.0
  for p in info.panels {
    panels_height += p.node.get_bounding_client_rect().bottom() -
      p.node.get_bounding_client_rect().top()
  }
  raw_set_size(
    cm,
    width,
    JsVal::from_double(new_height.as_double() - panels_height),
  )
  info.height = new_height.as_double()
}

///|
/// The editor's `setSize`, as overridden while panels are shown.
fn set_size(cm : Editor) -> Unit {
  match panels_info(cm) {
    Some(info) =>
      panels_set_size(cm, info, JsVal::undefined(), JsVal::undefined())
    None => raw_set_size(cm, JsVal::undefined(), JsVal::undefined())
  }
}

///|
fn init_panels(cm : Editor) -> PanelsInfo {
  let wrap = cm.get_wrapper_element()
  let height = computed_height(wrap)
  let info : PanelsInfo = {
    set_height: style_height(wrap),
    panels: [],
    wrapper: @js.create_element(@js.document(), "div"),
    height,
  }
  cm.state().ext()[panels_key] = JsVal::wrap(info)
  let has_focus = cm.has_focus()
  let scroll_pos = cm.get_scroll_info()
  match wrap.parent_node() {
    Some(p) => ignore(p.insert_before(info.wrapper, wrap))
    None => ()
  }
  ignore(info.wrapper.append_child(wrap))
  cm.scroll_to(x=scroll_pos.left, y=scroll_pos.top)
  if has_focus {
    cm.focus()
  }
  // Like the original, override the editor's setSize.
  let w = @jsapi.editor_to_js(cm)
  if !w.is_nullish() {
    w.set(
      "setSize",
      @jsapi.js_function(args => {
        match panels_info(cm) {
          Some(info) => panels_set_size(cm, info, args.index(0), args.index(1))
          None => raw_set_size(cm, args.index(0), args.index(1))
        }
        JsVal::undefined()
      }),
    )
  }
  info
}

///|
fn remove_panels(cm : Editor, info : PanelsInfo) -> Unit {
  cm.state().ext().remove(panels_key)
  let wrap = cm.get_wrapper_element()
  let has_focus = cm.has_focus()
  let scroll_pos = cm.get_scroll_info()
  match info.wrapper.parent_node() {
    Some(p) => ignore(p.replace_child(wrap, info.wrapper))
    None => ()
  }
  cm.scroll_to(x=scroll_pos.left, y=scroll_pos.top)
  if has_focus {
    cm.focus()
  }
  set_style_height(wrap, info.set_height)
  let w = @jsapi.editor_to_js(cm)
  if !w.is_nullish() {
    w.delete("setSize")
  }
  set_size(cm)
}

///|
fn is_at_top(cm : Editor, dom : Node) -> Bool {
  let mut sibling = dom.next_sibling()
  while sibling is Some(s) {
    if s.equal(cm.get_wrapper_element()) {
      return true
    }
    sibling = s.next_sibling()
  }
  false
}

///|
fn live(p : Panel?) -> Panel? {
  match p {
    Some(p) if !p.cleared => Some(p)
    _ => None
  }
}

///|
fn insert_before(parent : Node, node : Node, ref_ : Node?) -> Unit {
  match ref_ {
    Some(r) => ignore(parent.insert_before(node, r))
    None => ignore(parent.append_child(node))
  }
}

///|
/// Add a panel showing `node` above or below the editor.
pub fn add_panel(
  cm : Editor,
  node : Node,
  options~ : PanelOptions = PanelOptions::new(),
) -> Panel {
  let info = match panels_info(cm) {
    Some(i) => i
    None => init_panels(cm)
  }
  let wrapper = info.wrapper
  let cm_wrapper = cm.get_wrapper_element()
  let replace = live(options.replace)
  if live(options.after) is Some(_) {
    // (The original uses `before` here.)
    insert_before(wrapper, node, options.before.unwrap().node.next_sibling())
  } else if live(options.before) is Some(b) {
    insert_before(wrapper, node, Some(b.node))
  } else if replace is Some(r) {
    insert_before(wrapper, node, Some(r.node))
    r.clear(skip_remove=true)
  } else if options.position == Some("bottom") {
    ignore(wrapper.append_child(node))
  } else if options.position == Some("before-bottom") {
    insert_before(wrapper, node, cm_wrapper.next_sibling())
  } else if options.position == Some("after-top") {
    insert_before(wrapper, node, Some(cm_wrapper))
  } else {
    insert_before(wrapper, node, wrapper.first_child())
  }
  let height = match options.height {
    Some(h) if h != 0.0 => h
    _ => node.offset_height()
  }
  let panel : Panel = { cm, node, options, height, cleared: false, }
  info.panels.push(panel)
  set_size(cm)
  if options.stable && is_at_top(cm, node) {
    cm.scroll_to(y=cm.get_scroll_info().top + height)
  }
  panel
}

///|
/// Remove the panel.
pub fn Panel::clear(self : Panel, skip_remove~ : Bool = false) -> Unit {
  if self.cleared {
    return
  }
  self.cleared = true
  guard panels_info(self.cm) is Some(info) else { return }
  match info.panels.search_by(p => physical_equal(p, self)) {
    Some(i) => ignore(info.panels.remove(i))
    None => ()
  }
  set_size(self.cm)
  if self.options.stable && is_at_top(self.cm, self.node) {
    self.cm.scroll_to(y=self.cm.get_scroll_info().top - self.height)
  }
  ignore(info.wrapper.remove_child(self.node))
  if info.panels.length() == 0 && !skip_remove {
    remove_panels(self.cm, info)
  }
}

///|
/// Update the editor's size after the panel's content changed.
pub fn Panel::changed(self : Panel) -> Unit {
  let r = self.node.get_bounding_client_rect()
  self.height = r.bottom() - r.top()
  set_size(self.cm)
}

///|
extern "js" fn make_js_panel(
  node : Node,
  options : JsVal,
  clear : (Bool) -> Unit,
  changed : () -> Unit,
  state : () -> JsVal,
  mb : Panel,
) -> JsVal =
  #|(node, options, clear, changed, state, mb) => {
  #|  const p = {node, options, clear(skip) { clear(!!skip) }, changed() { changed() },
  #|    get height() { return state().height }, get cleared() { return state().cleared }}
  #|  Object.defineProperty(p, "__mbPanel", {value: mb})
  #|  return p
  #|}

///|
extern "js" fn js_panel_of(v : JsVal) -> JsVal = "(v) => v && v.__mbPanel || null"

///|
extern "js" fn throw_type_error(msg : String) -> Unit = "(m) => { throw new TypeError(m) }"

///|
fn panel_of_js(v : JsVal) -> Panel? {
  let p = js_panel_of(v)
  if p.is_nullish() {
    None
  } else {
    Some(p.unsafe_cast())
  }
}

///|
fn init {
  @jsapi.define_extension("addPanel", (cm, args) => {
    let node = Node::from_jsval(args.index(0))
    let o = if args.index(1).is_nullish() {
      JsVal::object()
    } else {
      args.index(1)
    }
    let after = panel_of_js(o.get("after"))
    let before = panel_of_js(o.get("before"))
    if live(after) is Some(_) && before is None {
      throw_type_error("Cannot read properties of undefined (reading 'node')")
    }
    let h = o.get("height")
    let position = o.get("position")
    let panel = add_panel(
      @jsapi.editor_of_js(cm),
      node,
      options=PanelOptions::new(
        position?=if position.is_nullish() {
          None
        } else {
          Some(position.as_string())
        },
        after?,
        before?,
        replace?=panel_of_js(o.get("replace")),
        height?=if h.truthy() { Some(h.as_double()) } else { None },
        stable=o.get("stable").truthy(),
      ),
    )
    make_js_panel(
      node,
      o,
      skip => panel.clear(skip_remove=skip),
      () => panel.changed(),
      () => {
        let st = JsVal::object()
        st.set("height", JsVal::from_double(panel.height))
        st.set("cleared", JsVal::from_bool(panel.cleared))
        st
      },
      panel,
    )
  })
}
