// The completion menu widget (part of the addon/hint/show-hint.js port).

///|
extern "js" fn is_mac() -> Bool = "() => typeof navigator != 'undefined' && /Mac/.test(navigator.platform)"

///|
extern "js" fn js_get_hint_element(hints : Node, el : JsVal) -> JsVal =
  #|(hints, el) => {
  #|  while (el && el != hints) {
  #|    if (el.nodeName.toUpperCase() === "LI" && el.parentNode == hints) return el
  #|    el = el.parentNode
  #|  }
  #|  return null
  #|}

///|
extern "js" fn event_target(e : Event) -> JsVal = "(e) => e.target || e.srcElement"

///|
extern "js" fn set_hint_id(elt : Node, i : Int32) -> Unit = "(e, i) => { e.hintId = i }"

///|
extern "js" fn container_offset(container : Node, owner : Node) -> JsVal =
  #|(container, ownerDocument) => {
  #|  var parentWindow = ownerDocument.defaultView || ownerDocument.parentWindow
  #|  var isContainerPositioned = ['absolute', 'relative', 'fixed'].indexOf(parentWindow.getComputedStyle(container).position) !== -1
  #|  var offsetParent = isContainerPositioned ? container : container.offsetParent
  #|  var offsetParentPosition = offsetParent.getBoundingClientRect()
  #|  var bodyPosition = ownerDocument.body.getBoundingClientRect()
  #|  return {left: offsetParentPosition.left - bodyPosition.left - offsetParent.scrollLeft,
  #|          top: offsetParentPosition.top - bodyPosition.top - offsetParent.scrollTop}
  #|}

///|
extern "js" fn window_size(owner : Node) -> JsVal =
  #|(ownerDocument) => {
  #|  var parentWindow = ownerDocument.defaultView || ownerDocument.parentWindow
  #|  return {w: parentWindow.innerWidth || Math.max(ownerDocument.body.offsetWidth, ownerDocument.documentElement.offsetWidth),
  #|          h: parentWindow.innerHeight || Math.max(ownerDocument.body.offsetHeight, ownerDocument.documentElement.offsetHeight),
  #|          scrollY: parentWindow.pageYOffset || (ownerDocument.documentElement || ownerDocument.body).scrollTop}
  #|}

///|
extern "js" fn bounding_box(n : Node, measure : Bool) -> JsVal =
  #|(n, measure) => { var r = measure ? n.getBoundingClientRect() : new DOMRect(); return {left: r.left, right: r.right, top: r.top, bottom: r.bottom} }

///|
fn num(v : JsVal, k : String) -> Double {
  v.get(k).as_double()
}

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
fn px(d : Double) -> String {
  num_str(d) + "px"
}

///|
fn Widget::new(completion : Completion, data : JsVal) -> Widget {
  // (The original's `Math.random(1e6)` floors to 0.)
  let id = "cm-complete-0"
  let cm = completion.cm
  let owner_document = cm.get_input_field().owner_document()
  let hints = @js.create_element(owner_document, "ul")
  hints.set_attribute("role", "listbox")
  hints.set_attribute("aria-expanded", "true")
  hints.set_prop("id", JsVal::from_string(id))
  let theme = match cm.get_option("theme") {
    String(s) => s
    _ => "default"
  }
  hints.set_class_name("CodeMirror-hints " + theme)
  let selected_hint = if data.get("selectedHint").truthy() {
    data.get("selectedHint").as_int()
  } else {
    0
  }
  let completions = data.get("list")
  for i in 0..<completions.length() {
    let elt = hints.append_child(@js.create_element(owner_document, "li"))
    let cur = completions.index(i)
    let mut class_name = hint_element_class +
      (if i != selected_hint { "" } else { " " + active_hint_element_class })
    if !cur.is_string() && !cur.get("className").is_nullish() {
      class_name = cur.get("className").as_string() + " " + class_name
    }
    elt.set_class_name(class_name)
    if i == selected_hint {
      elt.set_attribute("aria-selected", "true")
    }
    elt.set_prop("id", JsVal::from_string(id + "-" + i.to_string()))
    elt.set_attribute("role", "option")
    let render = if cur.is_string() {
      JsVal::undefined()
    } else {
      cur.get("render")
    }
    if render.truthy() {
      ignore(render.call3(elt.to_jsval(), data, cur))
    } else {
      let display = if cur.is_string() {
        JsVal::undefined()
      } else {
        cur.get("displayText")
      }
      let text = if display.truthy() {
        display.as_string()
      } else {
        get_text(cur)
      }
      ignore(elt.append_child(@js.create_text_node(owner_document, text)))
    }
    set_hint_id(elt, i)
  }
  let options = completion.options
  let container = if opt(options, "container").truthy() {
    Node::from_jsval(opt(options, "container"))
  } else {
    owner_document.body().unwrap()
  }
  let pos = cm.cursor_coords(
    pos?=if opt(options, "alignWithWord").truthy() {
      Some(pos_of(data.get("from")))
    } else {
      None
    },
  )
  let mut left = pos.left()
  let mut top = pos.bottom()
  let mut below = true
  let mut offset_left = 0.0
  let mut offset_top = 0.0
  if !container.equal(owner_document.body().unwrap()) {
    // We offset the cursor position because left and top are relative to
    // the offsetParent's top left corner.
    let off = container_offset(container, owner_document)
    offset_left = num(off, "left")
    offset_top = num(off, "top")
  }
  hints.set_style("left", px(left - offset_left))
  hints.set_style("top", px(top - offset_top))
  // If we're at the edge of the screen, then we want the menu to appear on
  // the left of the cursor.
  let win = window_size(owner_document)
  let win_w = num(win, "w")
  let win_h = num(win, "h")
  ignore(container.append_child(hints))
  let input = cm.get_input_field()
  input.set_attribute("aria-autocomplete", "list")
  input.set_attribute("aria-owns", id)
  input.set_attribute(
    "aria-activedescendant",
    id + "-" + selected_hint.to_string(),
  )
  let box_ = bounding_box(hints, opt(options, "moveOnOverlap").truthy())
  let scrolls = opt(options, "paddingForScrollbar").truthy() &&
    hints.scroll_height() > hints.client_height() + 1.0
  // Compute in the timeout to avoid reflow on init
  let start_scroll : Ref[@core.ScrollInfo?] = { val: None, }
  ignore(
    @js.set_timeout(() => start_scroll.val = Some(cm.get_scroll_info()), 0),
  )
  let overlap_y = num(box_, "bottom") - win_h
  if overlap_y > 0.0 {
    // Does not fit below
    let mut height = num(box_, "bottom") - num(box_, "top")
    let space_above = num(box_, "top") - (pos.bottom() - pos.top()) - 2.0
    if win_h - num(box_, "top") < space_above {
      // More room at the top
      if height > space_above {
        height = space_above
        hints.set_style("height", px(height))
      }
      top = pos.top() - height
      hints.set_style("top", px(top - offset_top))
      below = false
    } else {
      hints.set_style("height", px(win_h - num(box_, "top") - 2.0))
    }
  }
  let mut overlap_x = num(box_, "right") - win_w
  if scrolls {
    overlap_x += cm.display().native_bar_width()
  }
  if overlap_x > 0.0 {
    if num(box_, "right") - num(box_, "left") > win_w {
      hints.set_style("width", px(win_w - 5.0))
      overlap_x -= num(box_, "right") - num(box_, "left") - win_w
    }
    left = pos.left() - overlap_x - offset_left
    if left < 0.0 {
      left = 0.0
    }
    hints.set_style("left", px(left))
  }
  if scrolls {
    let mut node = hints.first_child()
    while node is Some(n) {
      n.set_style("paddingRight", px(cm.display().native_bar_width()))
      node = n.next_sibling()
    }
  }
  let widget : Widget = {
    completion,
    data,
    picked: false,
    hints,
    selected_hint,
    key_map: @commands.KeyMap::new(Map([])),
    on_blur: None,
    on_focus: None,
    on_scroll: None,
    id,
  }
  widget.key_map = build_key_map(completion, widget)
  cm.add_key_map(widget.key_map)
  if opt(options, "closeOnUnfocus").truthy() {
    let closing_on_blur : Ref[Int32?] = { val: None, }
    widget.on_blur = Some(
      cm.on("blur", _ => {
        closing_on_blur.val = Some(
          @js.set_timeout(() => completion.close(), 100),
        )
      }),
    )
    widget.on_focus = Some(
      cm.on("focus", _ => {
        match closing_on_blur.val {
          Some(t) => @js.clear_timeout(t)
          None => ()
        }
      }),
    )
  }
  widget.on_scroll = Some(
    cm.on("scroll", _ => {
      let cur_scroll = cm.get_scroll_info()
      let editor = cm.get_wrapper_element().get_bounding_client_rect()
      if start_scroll.val is None {
        start_scroll.val = Some(cm.get_scroll_info())
      }
      let start = start_scroll.val.unwrap()
      let new_top = top + start.top - cur_scroll.top
      let mut point = new_top - num(window_size(owner_document), "scrollY")
      if !below {
        point += hints.offset_height()
      }
      if point <= editor.top() || point >= editor.bottom() {
        return completion.close()
      }
      hints.set_style("top", px(new_top))
      hints.set_style("left", px(left + start.left - cur_scroll.left))
    }),
  )
  hints.add_event_listener("dblclick", e => {
    let t = js_get_hint_element(hints, event_target(e))
    if t.truthy() && !t.get("hintId").is_nullish() {
      widget.change_active(t.get("hintId").as_int())
      widget.pick()
    }
  })
  hints.add_event_listener("click", e => {
    let t = js_get_hint_element(hints, event_target(e))
    if t.truthy() && !t.get("hintId").is_nullish() {
      widget.change_active(t.get("hintId").as_int())
      if opt(options, "completeOnSingleClick").truthy() {
        widget.pick()
      }
    }
  })
  hints.add_event_listener("mousedown", _ => {
    ignore(@js.set_timeout(() => cm.focus(), 20))
  })
  // The first hint doesn't need to be scrolled to on init
  let (range_from, range_to) = widget.get_selected_hint_range()
  if range_from != 0 || range_to != 0 {
    widget.scroll_to_active()
  }
  signal(data, "select", [
    completions.index(widget.selected_hint),
    hints.child_at(widget.selected_hint).to_jsval(),
  ])
  widget
}

///|
fn Widget::close(self : Widget) -> Unit {
  match self.completion.widget {
    Some(w) if physical_equal(w, self) => ()
    _ => return
  }
  self.completion.widget = None
  match self.hints.parent_node() {
    Some(p) => ignore(p.remove_child(self.hints))
    None => ()
  }
  let cm = self.completion.cm
  ignore(cm.remove_key_map(self.key_map))
  let input = cm.get_input_field()
  input.remove_attribute("aria-activedescendant")
  input.remove_attribute("aria-owns")
  match self.on_blur {
    Some(f) => cm.off("blur", f)
    None => ()
  }
  match self.on_focus {
    Some(f) => cm.off("focus", f)
    None => ()
  }
  match self.on_scroll {
    Some(f) => cm.off("scroll", f)
    None => ()
  }
}

///|
fn Widget::disable(self : Widget) -> Unit {
  let cm = self.completion.cm
  ignore(cm.remove_key_map(self.key_map))
  self.key_map = @commands.KeyMap::new({ "Enter": Fn(_ => self.picked = true) })
  cm.add_key_map(self.key_map)
}

///|
fn Widget::pick(self : Widget) -> Unit {
  self.completion.pick(self.data, self.selected_hint)
}

///|
fn Widget::change_active(
  self : Widget,
  i : Int32,
  avoid_wrap~ : Bool = false,
) -> Unit {
  let n = list_length(self.data)
  let mut i = i
  if i >= n {
    i = if avoid_wrap { n - 1 } else { 0 }
  } else if i < 0 {
    i = if avoid_wrap { 0 } else { n - 1 }
  }
  if self.selected_hint == i {
    return
  }
  if self.selected_hint < self.hints.child_count() {
    let node = self.hints.child_at(self.selected_hint)
    node.set_class_name(
      replace_first(node.class_name(), " " + active_hint_element_class),
    )
    node.remove_attribute("aria-selected")
  }
  self.selected_hint = i
  let node = self.hints.child_at(i)
  node.set_class_name(node.class_name() + " " + active_hint_element_class)
  node.set_attribute("aria-selected", "true")
  self.completion.cm
  .get_input_field()
  .set_attribute("aria-activedescendant", node.get_prop("id").as_string())
  self.scroll_to_active()
  signal(self.data, "select", [self.data.get("list").index(i), node.to_jsval()])
}

///|
extern "js" fn replace_first(s : String, sub : String) -> String = "(s, sub) => s.replace(sub, '')"

///|
fn Widget::scroll_to_active(self : Widget) -> Unit {
  let (from, to) = self.get_selected_hint_range()
  let node1 = self.hints.child_at(from)
  let node2 = self.hints.child_at(to)
  let first_node = self.hints.first_child().unwrap()
  if node1.offset_top() < self.hints.scroll_top() {
    self.hints.set_scroll_top(node1.offset_top() - first_node.offset_top())
  } else if node2.offset_top() + node2.offset_height() >
    self.hints.scroll_top() + self.hints.client_height() {
    self.hints.set_scroll_top(
      node2.offset_top() +
      node2.offset_height() -
      self.hints.client_height() +
      first_node.offset_top(),
    )
  }
}

///|
fn Widget::screen_amount(self : Widget) -> Int32 {
  let h = self.hints.first_child().unwrap().offset_height()
  let n = (self.hints.client_height() / h).floor().to_int()
  if n == 0 || h == 0.0 {
    1
  } else {
    n
  }
}

///|
fn Widget::get_selected_hint_range(self : Widget) -> (Int32, Int32) {
  let margin = if opt(self.completion.options, "scrollMargin").truthy() {
    opt(self.completion.options, "scrollMargin").as_int()
  } else {
    0
  }
  let from = self.selected_hint - margin
  let to = self.selected_hint + margin
  let last = list_length(self.data) - 1
  (if from < 0 { 0 } else { from }, if to > last { last } else { to })
}

///|
extern "js" fn make_js_widget(
  pick : () -> Unit,
  change_active : (Int32, Bool) -> Unit,
  close : () -> Unit,
  state : () -> JsVal,
  hints : Node,
  data : JsVal,
) -> JsVal =
  #|(pick, changeActive, close, state, hints, data) => ({
  #|  hints, data,
  #|  pick() { pick() }, changeActive(i, avoidWrap) { changeActive(i, !!avoidWrap) }, close() { close() },
  #|  get selectedHint() { return state().selectedHint }, get picked() { return state().picked },
  #|})

///|
fn Widget::to_js(self : Widget) -> JsVal {
  make_js_widget(
    () => self.pick(),
    (i, avoid) => self.change_active(i, avoid_wrap=avoid),
    () => self.close(),
    () => {
      let st = JsVal::object()
      st.set("selectedHint", JsVal::from_int(self.selected_hint))
      st.set("picked", JsVal::from_bool(self.picked))
      st
    },
    self.hints,
    self.data,
  )
}

///|
/// The handle passed to custom key bindings (`{moveFocus, setFocus,
/// menuSize, length, close, pick, data}`).
fn handle_js(widget : Widget) -> JsVal {
  let h = JsVal::object()
  h.set(
    "moveFocus",
    @jsapi.js_function(args => {
      widget.change_active(
        widget.selected_hint + args.index(0).as_int(),
        avoid_wrap=args.index(1).truthy(),
      )
      JsVal::undefined()
    }),
  )
  h.set(
    "setFocus",
    @jsapi.js_function(args => {
      widget.change_active(args.index(0).as_int())
      JsVal::undefined()
    }),
  )
  h.set(
    "menuSize",
    @jsapi.js_function(_ => JsVal::from_int(widget.screen_amount())),
  )
  h.set("length", JsVal::from_int(list_length(widget.data)))
  h.set(
    "close",
    @jsapi.js_function(_ => {
      widget.completion.close()
      JsVal::undefined()
    }),
  )
  h.set(
    "pick",
    @jsapi.js_function(_ => {
      widget.pick()
      JsVal::undefined()
    }),
  )
  h.set("data", widget.data)
  h
}

///|
fn build_key_map(
  completion : Completion,
  widget : Widget,
) -> @commands.KeyMap[@core.Editor] {
  let move_focus = (n : Int32, avoid_wrap : Bool) => {
    widget.change_active(widget.selected_hint + n, avoid_wrap~)
  }
  let base : Map[String, @commands.KeyBinding[@core.Editor]] = {
    "Up": Fn(_ => move_focus(-1, false)),
    "Down": Fn(_ => move_focus(1, false)),
    "PageUp": Fn(_ => move_focus(-widget.screen_amount() + 1, true)),
    "PageDown": Fn(_ => move_focus(widget.screen_amount() - 1, true)),
    "Home": Fn(_ => widget.change_active(0)),
    "End": Fn(_ => widget.change_active(list_length(widget.data) - 1)),
    "Enter": Fn(_ => widget.pick()),
    "Tab": Fn(_ => widget.pick()),
    "Esc": Fn(_ => completion.close()),
  }
  if is_mac() {
    base["Ctrl-P"] = Fn(_ => move_focus(-1, false))
    base["Ctrl-N"] = Fn(_ => move_focus(1, false))
  }
  let custom = opt(completion.options, "customKeys")
  let ours : Map[String, @commands.KeyBinding[@core.Editor]] = if custom.truthy() {
    Map([])
  } else {
    base
  }
  let handle = handle_js(widget)
  let add_binding = (key : String, val : JsVal) => {
    let bound : @commands.KeyBinding[@core.Editor] = if !val.is_string() {
      Fn(cm => {
        let r = val.call2(ed(cm), handle)
        if r.strict_eq(@jsapi.js_pass()) {
          raise @commands.Pass
        }
      })
    } else {
      // This mechanism is deprecated
      match base.get(val.as_string()) {
        Some(b) => b
        None => Cmd(val.as_string())
      }
    }
    ours[key] = bound
  }
  if custom.truthy() {
    for key in custom.keys() {
      add_binding(key, custom.get(key))
    }
  }
  let extra = opt(completion.options, "extraKeys")
  if extra.truthy() {
    for key in extra.keys() {
      add_binding(key, extra.get(key))
    }
  }
  @commands.KeyMap::new(ours)
}
