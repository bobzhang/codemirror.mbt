// The completion menu (port of addon/hint/show-hint.js). Hint data keeps the
// original's JavaScript shape (`{list, from, to}` objects whose items are
// strings or objects, with events signalled on them), since hint sources,
// renderers and listeners are user code.

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node, type Event, type RegExp}

///|
let hint_element_class : String = "CodeMirror-hint"

///|
let active_hint_element_class : String = "CodeMirror-hint-active"

///|
fn cmjs() -> JsVal {
  @jsapi.js_codemirror()
}

///|
/// `CodeMirror.signal(emitter, type, ...args)`.
fn signal(emitter : JsVal, ty : String, args : Array[JsVal]) -> Unit {
  let all = [emitter, JsVal::from_string(ty)]
  all.append(args)
  ignore(cmjs().get("signal").apply(@jsapi.js_array_of(all)))
}

///|
fn ed(cm : Editor) -> JsVal {
  @jsapi.editor_to_js(cm)
}

///|
fn pos_js(p : Pos) -> JsVal {
  @jsapi.pos_to_js(p)
}

///|
fn pos_of(v : JsVal) -> Pos {
  @jsapi.pos_of_js(v)
}

///|
/// A completion session (`cm.state.completionActive`).
pub struct Completion {
  cm : Editor
  options : JsVal
  mut widget : Widget?
  mut debounce : Int32
  mut tick : Int32?
  start_pos : Pos
  start_len : Int32
  mut activity_func : ((Array[@core.EvArg]) -> Unit)?
  mut data : JsVal
  /// The JS object exposed as `cm.state.completionActive`.
  mut js : JsVal
}

///|
/// The menu of a completion.
pub struct Widget {
  completion : Completion
  data : JsVal
  mut picked : Bool
  hints : Node
  mut selected_hint : Int32
  mut key_map : @commands.KeyMap[@core.Editor]
  mut on_blur : ((Array[@core.EvArg]) -> Unit)?
  mut on_focus : ((Array[@core.EvArg]) -> Unit)?
  mut on_scroll : ((Array[@core.EvArg]) -> Unit)?
  id : String
}

///|
let completion_key : String = "completionActive"

///|
fn active_completion(cm : Editor) -> Completion? {
  match cm.state().ext().get(completion_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
fn set_active_completion(cm : Editor, c : Completion?) -> Unit {
  let w = ed(cm)
  match c {
    Some(c) => {
      cm.state().ext()[completion_key] = JsVal::wrap(c)
      if !w.is_nullish() {
        w.get("state").set(completion_key, c.js)
      }
    }
    None => {
      cm.state().ext().remove(completion_key)
      if !w.is_nullish() {
        w.get("state").set(completion_key, JsVal::null())
      }
    }
  }
}

///|
fn opt(options : JsVal, key : String) -> JsVal {
  options.get(key)
}

///|
fn list_length(data : JsVal) -> Int32 {
  data.get("list").length()
}

///|
fn get_text(completion : JsVal) -> String {
  if completion.is_string() {
    completion.as_string()
  } else {
    completion.get("text").as_string()
  }
}

///|
extern "js" fn cancel_animation_frame(id : Int32) -> Unit =
  #|(id) => (typeof cancelAnimationFrame == "function" ? cancelAnimationFrame : clearTimeout)(id)

///|
fn Completion::active(self : Completion) -> Bool {
  match active_completion(self.cm) {
    Some(c) => physical_equal(c, self)
    None => false
  }
}

///|
pub fn Completion::close(self : Completion) -> Unit {
  if !self.active() {
    return
  }
  set_active_completion(self.cm, None)
  self.tick = None
  match self.activity_func {
    Some(f) => self.cm.off("cursorActivity", f)
    None => ()
  }
  match self.widget {
    Some(w) => {
      if !self.data.is_nullish() {
        signal(self.data, "close", [])
      }
      w.close()
    }
    None => ()
  }
  self.cm.signal("endCompletion", [Ed(self.cm)])
}

///|
pub fn Completion::pick(self : Completion, data : JsVal, i : Int32) -> Unit {
  let completion = data.get("list").index(i)
  self.cm.operation(() => {
    let h = if completion.is_string() {
      JsVal::undefined()
    } else {
      completion.get("hint")
    }
    if h.truthy() {
      ignore(h.call3(ed(self.cm), data, completion))
    } else {
      let from = if !completion.is_string() && completion.get("from").truthy() {
        completion.get("from")
      } else {
        data.get("from")
      }
      let to = if !completion.is_string() && completion.get("to").truthy() {
        completion.get("to")
      } else {
        data.get("to")
      }
      self.cm.replace_range(
        get_text(completion),
        pos_of(from),
        to=pos_of(to),
        origin="complete",
      )
    }
    signal(data, "pick", [completion])
    self.cm.scroll_into_view()
  })
  if opt(self.options, "closeOnPick").truthy() {
    self.close()
  }
}

///|
fn Completion::cursor_activity(self : Completion) -> Unit {
  if self.debounce != 0 {
    cancel_animation_frame(self.debounce)
    self.debounce = 0
  }
  let ident_start = if self.data.truthy() {
    pos_of(self.data.get("from"))
  } else {
    self.start_pos
  }
  let pos = self.cm.get_cursor()
  let line = self.cm.get_line(pos.line).unwrap_or("")
  let close_chars : RegExp = RegExp::from_jsval(
    opt(self.options, "closeCharacters"),
  )
  if pos.line != self.start_pos.line ||
    line.length() - pos.ch != self.start_len - self.start_pos.ch ||
    pos.ch < ident_start.ch ||
    self.cm.something_selected() ||
    pos.ch == 0 ||
    close_chars.matches(@js.str_char_at(line, pos.ch - 1)) {
    self.close()
  } else {
    self.debounce = @js.request_animation_frame(() => self.update(false))
    match self.widget {
      Some(w) => w.disable()
      None => ()
    }
  }
}

///|
fn Completion::update(self : Completion, first : Bool) -> Unit {
  guard self.tick is Some(t) else { return }
  let my_tick = t + 1
  self.tick = Some(my_tick)
  fetch_hints(opt(self.options, "hint"), self.cm, self.options, data => {
    if self.tick == Some(my_tick) {
      self.finish_update(data, first)
    }
  })
}

///|
fn Completion::finish_update(
  self : Completion,
  data : JsVal,
  first : Bool,
) -> Unit {
  if self.data.truthy() {
    signal(self.data, "update", [])
  }
  let picked = match self.widget {
    Some(w) if w.picked => true
    _ => first && opt(self.options, "completeSingle").truthy()
  }
  match self.widget {
    Some(w) => w.close()
    None => ()
  }
  self.data = data
  if data.truthy() && list_length(data) > 0 {
    if picked && list_length(data) == 1 {
      self.pick(data, 0)
    } else {
      self.widget = Some(Widget::new(self, data))
      signal(data, "shown", [])
    }
  }
}

///|
/// Call a hint function (sync, async or promise-returning) and pass its
/// result to `callback`.
fn fetch_hints(
  hint : JsVal,
  cm : Editor,
  options : JsVal,
  callback : (JsVal) -> Unit,
) -> Unit {
  let cb = @jsapi.js_function(args => {
    callback(args.index(0))
    JsVal::undefined()
  })
  if hint.get("async").truthy() {
    ignore(hint.call3(ed(cm), cb, options))
  } else {
    let result = hint.call2(ed(cm), options)
    if result.truthy() && result.get("then").truthy() {
      ignore(call_method1(result.get("then"), result, cb))
    } else {
      callback(result)
    }
  }
}

///|
extern "js" fn call_method1(f : JsVal, this_ : JsVal, a : JsVal) -> JsVal = "(f, t, a) => f.call(t, a)"

///|
extern "js" fn assign_defined(target : JsVal, source : JsVal) -> Unit =
  #|(t, s) => { if (s) for (var prop in s) if (s[prop] !== undefined) t[prop] = s[prop] }

///|
extern "js" fn new_object_copy(source : JsVal) -> JsVal =
  #|(s) => { var out = {}; for (var prop in s) out[prop] = s[prop]; return out }

///|
fn default_options() -> JsVal {
  let o = JsVal::object()
  o.set("hint", cmjs().get("hint").get("auto"))
  o.set("completeSingle", JsVal::from_bool(true))
  o.set("alignWithWord", JsVal::from_bool(true))
  o.set("closeCharacters", RegExp::new("[\\s()\\[\\]{};:>,]").to_jsval())
  o.set("closeOnPick", JsVal::from_bool(true))
  o.set("closeOnUnfocus", JsVal::from_bool(true))
  o.set("updateOnCursorActivity", JsVal::from_bool(true))
  o.set("completeOnSingleClick", JsVal::from_bool(true))
  o.set("container", JsVal::null())
  o.set("customKeys", JsVal::null())
  o.set("extraKeys", JsVal::null())
  o.set("paddingForScrollbar", JsVal::from_bool(true))
  o.set("moveOnOverlap", JsVal::from_bool(true))
  o
}

///|
let default_options_obj : Ref[JsVal?] = { val: None, }

///|
fn parse_options(cm : Editor, pos : Pos, options : JsVal) -> JsVal {
  let defaults = match default_options_obj.val {
    Some(d) => d
    None => {
      let d = default_options()
      default_options_obj.val = Some(d)
      d
    }
  }
  let out = new_object_copy(defaults)
  let editor = @jsapi.js_option(cm, "hintOptions")
  if editor.truthy() {
    assign_defined(out, editor)
  }
  if options.truthy() {
    assign_defined(out, options)
  }
  let hint = out.get("hint")
  if hint.truthy() && hint.get("resolve").truthy() {
    out.set(
      "hint",
      call_method2(hint.get("resolve"), hint, ed(cm), pos_js(pos)),
    )
  }
  out
}

///|
extern "js" fn call_method2(
  f : JsVal,
  this_ : JsVal,
  a : JsVal,
  b : JsVal,
) -> JsVal = "(f, t, a, b) => f.call(t, a, b)"

///|
extern "js" fn make_js_completion(
  close : () -> Unit,
  active : () -> Bool,
  pick : (JsVal, Int32) -> Unit,
  options : JsVal,
  state : () -> JsVal,
) -> JsVal =
  #|(close, active, pick, options, state) => ({
  #|  options,
  #|  close() { close() }, active() { return active() }, pick(data, i) { pick(data, i) },
  #|  get data() { return state().data }, get widget() { return state().widget },
  #|})

///|
/// Open the completion menu (`cm.showHint(options)`).
pub fn show_hint(cm : Editor, options : JsVal) -> Unit {
  let options = parse_options(cm, cm.get_cursor(which="start"), options)
  let selections = cm.list_selections()
  if selections.length() > 1 {
    return
  }
  // By default, don't allow completion when something is selected. A hint
  // function can have a `supportsSelection` property to indicate that it can
  // handle selections.
  if cm.something_selected() {
    if !opt(options, "hint").get("supportsSelection").truthy() {
      return
    }
    // Don't try with cross-line selections
    for s in selections {
      if s.head().line != s.anchor().line {
        return
      }
    }
  }
  match active_completion(cm) {
    Some(c) => c.close()
    None => ()
  }
  let start_pos = cm.get_cursor(which="start")
  let completion : Completion = {
    cm,
    options,
    widget: None,
    debounce: 0,
    tick: Some(0),
    start_pos,
    start_len: cm.get_line(start_pos.line).unwrap_or("").length() -
    cm.get_selection().length(),
    activity_func: None,
    data: JsVal::null(),
    js: JsVal::null(),
  }
  completion.js = make_js_completion(
    () => completion.close(),
    () => completion.active(),
    (data, i) => completion.pick(data, i),
    options,
    () => {
      let st = JsVal::object()
      st.set("data", completion.data)
      st.set(
        "widget",
        match completion.widget {
          Some(w) => w.to_js()
          None => JsVal::null()
        },
      )
      st
    },
  )
  if opt(options, "updateOnCursorActivity").truthy() {
    completion.activity_func = Some(
      cm.on("cursorActivity", _ => completion.cursor_activity()),
    )
  }
  set_active_completion(cm, Some(completion))
  if !opt(options, "hint").truthy() {
    return
  }
  cm.signal("startCompletion", [Ed(cm)])
  completion.update(true)
}

///|
/// Close the completion menu, if open.
pub fn close_hint(cm : Editor) -> Unit {
  match active_completion(cm) {
    Some(c) => c.close()
    None => ()
  }
}
