// Conversions between MoonBit core values and JavaScript values.

///|
using @js {type JsVal}

///|
let j_ref : Ref[JsVal] = { val: JsVal::null(), }

///|
fn j(name : String) -> JsVal {
  j_ref.val.get(name)
}

///|
fn js_str(s : String) -> JsVal {
  JsVal::from_string(s)
}

///|
fn js_int(i : Int32) -> JsVal {
  JsVal::from_int(i)
}

///|
fn js_num(d : Double) -> JsVal {
  JsVal::from_double(d)
}

///|
fn js_bool(b : Bool) -> JsVal {
  JsVal::from_bool(b)
}

///|
fn js_opt_str(s : String?) -> JsVal {
  match s {
    Some(s) => js_str(s)
    None => JsVal::null()
  }
}

///|
fn js_array(items : Array[JsVal]) -> JsVal {
  let a = JsVal::array()
  for x in items {
    a.push(x)
  }
  a
}

///|
fn js_str_array(items : Array[String]) -> JsVal {
  js_array(items.map(js_str))
}

///|
fn str_array_of(v : JsVal) -> Array[String] {
  let n = v.length()
  Array::makei(n, i => v.index(i).as_string())
}

///|
fn opt_str_of(v : JsVal) -> String? {
  if v.is_nullish() {
    None
  } else {
    Some(v.as_string())
  }
}

///|
fn opt_int_of(v : JsVal) -> Int32? {
  if v.is_nullish() {
    None
  } else {
    Some(v.as_int())
  }
}

///|
fn pos_of(v : JsVal) -> @selection.Pos {
  let line = v.get("line").as_int()
  let chv = v.get("ch")
  let ch = if chv.is_nullish() { 1 << 30 } else { chv.as_int() }
  let st = v.get("sticky")
  let sticky : @selection.Sticky? = if st.is_string() {
    match st.as_string() {
      "before" => Some(Before)
      "after" => Some(After)
      _ => None
    }
  } else {
    None
  }
  @selection.Pos::new(line, ch, sticky?)
}

///|
fn pos_to(p : @selection.Pos) -> JsVal {
  // Preserve identity: the same MoonBit position maps to the same JS object.
  let holder = JsVal::wrap(p)
  let cached = holder.get("__js")
  if !cached.is_nullish() &&
    js_get_int(cached, "line") == p.line() &&
    js_get_int(cached, "ch") == p.ch() {
    return cached
  }
  let r = pos_to_fresh(p)
  holder.set_hidden("__js", r)
  r
}

///|
fn pos_to_fresh(p : @selection.Pos) -> JsVal {
  let sticky = match p.sticky() {
    Some(Before) => js_str("before")
    Some(After) => js_str("after")
    None => JsVal::null()
  }
  let r = j("Pos").call3(js_int(p.line()), js_int(p.ch()), sticky)
  if p.x_rel() != 0.0 {
    r.set("xRel", js_num(p.x_rel()))
  }
  if p.outside() != 0 {
    r.set("outside", js_int(p.outside()))
  }
  if p.hit_side() {
    r.set("hitSide", js_bool(true))
  }
  r
}

///|
fn range_to(r : @selection.Range) -> JsVal {
  let holder = JsVal::wrap(r)
  let cached = holder.get("__js")
  if !cached.is_nullish() {
    match r.goal_column {
      Some(g) => cached.set("goalColumn", js_num(g))
      None => ()
    }
    return cached
  }
  let v = j("Range").call2(pos_to(r.anchor()), pos_to(r.head()))
  holder.set_hidden("__js", v)
  match r.goal_column {
    Some(g) => v.set("goalColumn", js_num(g))
    None => ()
  }
  v
}

///|
fn coords_to(c : @commands.Coords) -> JsVal {
  let o = JsVal::object()
  o.set("left", js_num(c.left()))
  o.set("right", js_num(c.right()))
  o.set("top", js_num(c.top()))
  o.set("bottom", js_num(c.bottom()))
  match c.other() {
    Some(other) => o.set("other", coords_to(other))
    None => ()
  }
  o
}

///|
fn line_to(l : @model.Line) -> JsVal {
  j("wrapLine").call1(JsVal::wrap(l))
}

///|
fn line_of(v : JsVal) -> @model.Line {
  v.unsafe_cast()
}

///|
fn doc_to(d : @model.Doc) -> JsVal {
  j("wrapDoc").call1(JsVal::wrap(d))
}

///|
fn doc_of(v : JsVal) -> @model.Doc {
  v.unsafe_cast()
}

///|
fn ed_of(v : JsVal) -> @core.Editor {
  v.unsafe_cast()
}

///|
fn ed_to(cm : @core.Editor) -> JsVal {
  j("wrapEditor").call1(JsVal::wrap(cm))
}

///|
fn marker_to(m : @model.TextMarker) -> JsVal {
  j("wrapMarker").call1(JsVal::wrap(m))
}

///|
fn marker_of(v : JsVal) -> @model.TextMarker {
  v.unsafe_cast()
}

///|
fn widget_to(w : @model.LineWidget) -> JsVal {
  j("wrapWidget").call1(JsVal::wrap(w))
}

///|
fn widget_of(v : JsVal) -> @model.LineWidget {
  v.unsafe_cast()
}

///|
fn change_to(c : @model.ChangeObj) -> JsVal {
  let o = JsVal::object()
  o.set("from", pos_to(c.from()))
  o.set("to", pos_to(c.to()))
  o.set("text", js_str_array(c.text()))
  match c.removed() {
    Some(r) => o.set("removed", js_str_array(r))
    None => ()
  }
  o.set("origin", js_opt_str(c.origin()))
  o
}

///|
extern "js" fn make_before_change(
  from : JsVal,
  to : JsVal,
  text : JsVal,
  origin : JsVal,
  cancel : () -> Unit,
  update : (JsVal, JsVal, JsVal, JsVal, Bool) -> Unit,
  can_update : Bool,
) -> JsVal =
  #|(from, to, text, origin, cancel, update, canUpdate) => {
  #|  const obj = {canceled: false, from, to, text, origin,
  #|    cancel: () => { obj.canceled = true; cancel() }}
  #|  if (canUpdate) obj.update = (from, to, text, origin) => {
  #|    if (from) obj.from = from
  #|    if (to) obj.to = to
  #|    if (text) obj.text = text
  #|    if (origin !== undefined) obj.origin = origin
  #|    update(from || null, to || null, text || null, origin === undefined ? null : origin, origin !== undefined)
  #|  }
  #|  return obj
  #|}

///|
fn before_change_to(bc : @model.BeforeChange) -> JsVal {
  make_before_change(
    pos_to(bc.from()),
    pos_to(bc.to()),
    js_str_array(bc.text()),
    js_opt_str(bc.origin()),
    () => bc.cancel(),
    (from, to, text, origin, has_origin) => {
      let from = if from.is_nullish() { None } else { Some(pos_of(from)) }
      let to = if to.is_nullish() { None } else { Some(pos_of(to)) }
      let text = if text.is_nullish() { None } else { Some(str_array_of(text)) }
      if has_origin {
        bc.update(
          from?,
          to?,
          text?,
          origin=if origin.is_nullish() { "" } else { origin.as_string() },
        )
      } else {
        bc.update(from?, to?, text?)
      }
    },
    bc.can_update,
  )
}

///|
extern "js" fn make_before_sel(
  ranges : JsVal,
  origin : JsVal,
  update : (JsVal) -> Unit,
) -> JsVal =
  #|(ranges, origin, update) => {
  #|  return {ranges, origin, update(rs) { this.ranges = rs; update(rs) }}
  #|}

///|
fn ranges_of(v : JsVal) -> Array[@selection.Range] {
  Array::makei(v.length(), i => {
    let r = v.index(i)
    let anchor = pos_of(r.get("anchor"))
    let head = if r.get("head").is_nullish() {
      anchor
    } else {
      pos_of(r.get("head"))
    }
    @selection.Range::new(anchor, head)
  })
}

///|
fn before_sel_to(bs : @model.BeforeSelectionChange) -> JsVal {
  make_before_sel(
    js_array(bs.ranges().map(range_to)),
    js_opt_str(bs.origin()),
    rs => bs.update(ranges_of(rs)),
  )
}

///|
fn doc_ev_arg_to(a : @model.DocEvArg) -> JsVal {
  match a {
    DocArg(d) => doc_to(d)
    Change(c) => change_to(c)
    BeforeChangeArg(bc) => before_change_to(bc)
    BeforeSel(bs) => before_sel_to(bs)
    LineArg(l) => line_to(l)
    PosArg(p) => pos_to(p)
  }
}

///|
fn ev_arg_to(a : @core.EvArg) -> JsVal {
  match a {
    Ed(cm) => ed_to(cm)
    DocArg(d) => doc_to(d)
    Change(c) => change_to(c)
    Changes(cs) => js_array(cs.map(change_to))
    BeforeChangeArg(bc) => before_change_to(bc)
    BeforeSel(bs) => before_sel_to(bs)
    Ev(e) => e.to_jsval()
    NodeArg(n) => n.to_jsval()
    LineArg(l) => line_to(l)
    Marker(m) => marker_to(m)
    Widget(w) => widget_to(w)
    IntArg(i) => js_int(i)
    Str(s) => js_str(s)
    BoolArg(b) => js_bool(b)
    PosArg(p) => pos_to(p)
    Any(v) => v
    Null => JsVal::null()
  }
}

///|
fn opts_scroll(opts : JsVal) -> Bool {
  if opts.is_nullish() {
    true
  } else {
    let s = opts.get("scroll")
    !(s.is_bool() && !s.as_bool())
  }
}

///|
fn opts_origin(opts : JsVal) -> String? {
  if opts.is_nullish() {
    None
  } else {
    opt_str_of(opts.get("origin"))
  }
}

///|
fn opts_bias(opts : JsVal) -> Int32? {
  if opts.is_nullish() {
    None
  } else {
    let b = opts.get("bias")
    if b.is_number() {
      Some(b.as_int())
    } else {
      None
    }
  }
}

///|
/// Convert a JavaScript value to JSON, dropping functions.
extern "js" fn to_json_string(v : JsVal) -> String =
  #|(v) => {
  #|  const seen = new WeakSet()
  #|  try {
  #|    const s = JSON.stringify(v, (k, x) => {
  #|      if (typeof x == 'function' || x instanceof RegExp || (typeof k == 'string' && k.startsWith('__'))) return undefined
  #|      if (x && typeof x == 'object') { if (seen.has(x)) return undefined; seen.add(x) }
  #|      return x
  #|    })
  #|    return s === undefined ? 'null' : s
  #|  } catch (e) { return 'null' }
  #|}

///|
fn json_of(v : JsVal) -> Json {
  @json.parse(to_json_string(v)) catch {
    _ => Json::null()
  }
}

///|
extern "js" fn json_to_js(s : String) -> JsVal = "(s) => JSON.parse(s)"

///|
fn js_of_json(j : Json) -> JsVal {
  json_to_js(j.stringify())
}

///|
/// An indentation request from JavaScript, as upstream's `indentLine` reads
/// it: a number indents by that many columns, a name ("smart", "prev",
/// "add", "subtract") asks for that, null or undefined means "add", and
/// anything else (including a numeric string) removes the indentation.
/// Like upstream, NaN removes the indentation and so does an outdent past
/// the Int32 range; offsets are truncated, and a huge indent saturates (the
/// model refuses one past a million columns).
fn indent_how_of(v : JsVal) -> @model.IndentHow {
  match v.type_of() {
    "number" => {
      let d = v.as_double()
      if d.is_nan() || d <= -2147483648.0 {
        Clear
      } else if d >= 2147483647.0 {
        By(2147483647)
      } else {
        By(d.to_int())
      }
    }
    "string" => @model.IndentHow::from_name(v.as_string())
    "null" | "undefined" => Add
    _ => Clear
  }
}
