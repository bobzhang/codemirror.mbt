// Glue code between CodeMirror and Tern (port of addon/tern/tern.js).
// worker.js stays a plain script: it runs Tern inside a Web Worker and never
// touches CodeMirror. Tern's requests and responses are kept as JS values.

///|
using @core {type Editor, type Handler}

///|
using @model {type Doc, type DocHandler}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node, type RegExp}

///|
let cls : String = "CodeMirror-Tern-"

///|
let big_doc : Int32 = 250

///|
priv struct Changed {
  mut from : Int32
  mut to : Int32
}

///|
priv struct DocData {
  doc : Doc
  name : String
  mut changed : Changed?
  mut js : JsVal
}

///|
priv struct FnArg {
  name : String?
  type_ : String
}

///|
priv struct FnType {
  args : Array[FnArg]
  rettype : String?
}

///|
priv struct ArgHints {
  start : Pos
  type_ : FnType
  name : JsVal
  guess : JsVal
  doc : Doc
}

///|
priv struct Tooltip {
  node : Node
  mut clear : (() -> Unit)?
}

///|
priv struct TernServer {
  options : JsVal
  docs : Map[String, DocData]
  mut server : JsVal
  mut worker : JsVal
  mut cached_arg_hints : ArgHints?
  mut active_arg_hints : Tooltip?
  jump_stack : JsVal
  mut track_change : DocHandler
  mut get_hint : JsVal
}

// ---- JS helpers ----

///|
fn opt(o : JsVal, k : String) -> JsVal {
  if o.is_nullish() {
    JsVal::undefined()
  } else {
    o.get(k)
  }
}

///|
extern "js" fn js_pos(line : JsVal, ch : JsVal) -> JsVal = "(l, c) => CodeMirror.Pos(l, c)"

///|
extern "js" fn js_on(obj : JsVal, ty : String, f : JsVal) -> Unit = "(o, t, f) => CodeMirror.on(o, t, f)"

///|
extern "js" fn new_tern_server(o : JsVal) -> JsVal = "(o) => new tern.Server(o)"

///|
extern "js" fn console_error(v : JsVal) -> Unit = "(v) => window.console.error(v)"

///|
extern "js" fn console_log(v : JsVal) -> Unit = "(v) => window.console.log(v)"

///|
extern "js" fn window_open(url : JsVal) -> Unit = "(u) => { window.open(u) }"

///|
extern "js" fn page_offset() -> (Double, Double) = "() => [window.pageXOffset, window.pageYOffset]"

///|
extern "js" fn js_string_of(v : JsVal) -> String = "(v) => String(v)"

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
extern "js" fn or3(a : JsVal, b : JsVal, c : JsVal) -> JsVal = "(a, b, c) => a || b || c"

///|
extern "js" fn for_in_assign(target : JsVal, src : JsVal) -> Unit =
  #|(t, s) => { for (var prop in s) t[prop] = s[prop] }

///|
/// 0: string, 1: editor, 2: doc, 3: other.
extern "js" fn classify_id(v : JsVal) -> Int32 =
  #|(v) => typeof v == "string" ? 0 : v instanceof CodeMirror ? 1 : v instanceof CodeMirror.Doc ? 2 : 3

///|
extern "js" fn bounding_rect(n : Node) -> JsVal = "(n) => n.getBoundingClientRect()"

///|
extern "js" fn related_target(e : @js.Event) -> JsVal = "(e) => e.relatedTarget || e.toElement"

///|
extern "js" fn query_selector(sel : String) -> JsVal = "(s) => document.querySelector(s)"

///|
extern "js" fn new_worker(script : JsVal) -> JsVal = "(s) => new Worker(s)"

///|
extern "js" fn null_proto_object() -> JsVal = "() => Object.create(null)"

///|
fn obj(pairs : Array[(String, JsVal)]) -> JsVal {
  let o = JsVal::object()
  for p in pairs {
    o.set(p.0, p.1)
  }
  o
}

///|
fn str(s : String) -> JsVal {
  JsVal::from_string(s)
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
fn line_of(v : JsVal) -> Int32 {
  v.get("line").as_int()
}

///|
fn line_text(doc : Doc, n : Int32) -> String {
  doc.get_line(n).unwrap_or("")
}

///|
fn text_node(s : String) -> Node {
  @js.create_text_node(@js.document(), s)
}

///|
/// `elt(tag, cls, ...children)`: string children become text nodes.
fn elt(tag : String, class_name : String?, children : Array[JsVal]) -> Node {
  let e = @js.create_element(@js.document(), tag)
  match class_name {
    Some(c) if c != "" => e.set_class_name(c)
    _ => ()
  }
  for c in children {
    if c.is_string() {
      ignore(e.append_child(text_node(c.as_string())))
    } else {
      ignore(e.append_child(Node::from_jsval(c)))
    }
  }
  e
}

///|
fn remove(node : Node?) -> Unit {
  match node {
    Some(n) =>
      match n.parent_node() {
        Some(p) => ignore(p.remove_child(n))
        None => ()
      }
    None => ()
  }
}

// ---- The server object ----

///|
fn TernServer::new(options : JsVal) -> TernServer {
  let options = if options.truthy() { options } else { JsVal::object() }
  let mut plugins = options.get("plugins")
  if !plugins.truthy() {
    plugins = JsVal::object()
    options.set("plugins", plugins)
  }
  if !plugins.get("doc_comment").truthy() {
    plugins.set("doc_comment", JsVal::from_bool(true))
  }
  let ts : TernServer = {
    options,
    docs: Map([]),
    server: JsVal::null(),
    worker: JsVal::null(),
    cached_arg_hints: None,
    active_arg_hints: None,
    jump_stack: JsVal::array(),
    track_change: _ => (),
    get_hint: JsVal::null(),
  }
  if options.get("useWorker").truthy() {
    ts.server = worker_server(ts)
  } else {
    let defs = options.get("defs")
    ts.server = new_tern_server(
      obj([
        (
          "getFile",
          @jsapi.js_function(args => {
            get_file(ts, args.index(0).as_string(), args.index(1))
            JsVal::undefined()
          }),
        ),
        ("async", JsVal::from_bool(true)),
        ("defs", if defs.truthy() { defs } else { JsVal::array() }),
        ("plugins", plugins),
      ]),
    )
  }
  ts.track_change = args => {
    match (args.get(0), args.get(1)) {
      (Some(DocArg(doc)), Some(Change(change))) =>
        track_change(ts, doc, change.from, change.to, change.text.length())
      _ => ()
    }
  }
  ts.get_hint = @jsapi.js_function(args => {
    hint(ts, @jsapi.editor_of_js(args.index(0)), args.index(1))
    JsVal::undefined()
  })
  ts.get_hint.set("async", JsVal::from_bool(true))
  ts
}

///|
fn add_doc(ts : TernServer, name : String, doc : Doc) -> DocData {
  let data : DocData = { doc, name, changed: None, js: JsVal::null(), }
  data.js = doc_data_to_js(data)
  ignore(
    ts.server.method_call(
      "addFile",
      @jsapi.js_array_of([str(name), doc_value(ts, data)]),
    ),
  )
  ignore(doc.on("change", ts.track_change))
  ts.docs[name] = data
  data
}

///|
fn del_doc(ts : TernServer, id : JsVal) -> Unit {
  match resolve_doc(ts, id) {
    Some(found) => {
      found.doc.off("change", ts.track_change)
      ts.docs.remove(found.name)
      ignore(
        ts.server.method_call("delFile", @jsapi.js_array_of([str(found.name)])),
      )
    }
    None => ()
  }
}

///|
fn hide_doc(ts : TernServer, id : JsVal) -> Unit {
  close_arg_hints(ts)
  match resolve_doc(ts, id) {
    Some(found) if found.changed is Some(_) => send_doc(ts, found)
    _ => ()
  }
}

///|
fn complete(ts : TernServer, cm : Editor) -> Unit {
  @hint.show_hint(cm, obj([("hint", ts.get_hint)]))
}

///|
fn request(
  ts : TernServer,
  cm : Editor,
  query : JsVal,
  c : (JsVal, JsVal) -> Unit,
  pos : JsVal,
) -> Unit {
  let doc = find_doc(ts, cm.get_doc(), None)
  let req = build_request(ts, doc, query, pos)
  let q = req.get("query")
  let query_options = ts.options.get("queryOptions")
  if q.truthy() && query_options.truthy() {
    let extra = query_options.get(js_string_of(q.get("type")))
    if extra.truthy() {
      for_in_assign(q, extra)
    }
  }
  ignore(
    ts.server.method_call(
      "request",
      @jsapi.js_array_of([
        req,
        @jsapi.js_function(args => {
          let error = args.index(0)
          let mut data = args.index(1)
          let filter = ts.options.get("responseFilter")
          if !error.truthy() && filter.truthy() {
            data = filter.apply(
              @jsapi.js_array_of([doc.js, query, req, error, data]),
            )
          }
          c(error, data)
          JsVal::undefined()
        }),
      ]),
    ),
  )
}

///|
fn destroy(ts : TernServer) -> Unit {
  close_arg_hints(ts)
  if ts.worker.truthy() {
    ignore(ts.worker.method_call("terminate", JsVal::array()))
    ts.worker = JsVal::null()
  }
}

///|
fn get_file(ts : TernServer, name : String, c : JsVal) -> Unit {
  match ts.docs.get(name) {
    Some(buf) => ignore(c.call1(doc_value(ts, buf)))
    None => {
      let gf = ts.options.get("getFile")
      if gf.truthy() {
        ignore(gf.call2(str(name), c))
      } else {
        ignore(c.call1(JsVal::null()))
      }
    }
  }
}

///|
fn find_doc(ts : TernServer, doc : Doc, name : String?) -> DocData {
  for _, cur in ts.docs {
    if physical_equal(cur.doc, doc) {
      return cur
    }
  }
  let name = match name {
    Some(n) if n != "" => n
    _ => {
      let mut i = 0
      while true {
        let n = "[doc" + (if i == 0 { "" } else { i.to_string() }) + "]"
        if !ts.docs.contains(n) {
          break n
        }
        i += 1
      } nobreak {
        ""
      }
    }
  }
  add_doc(ts, name, doc)
}

///|
fn resolve_doc(ts : TernServer, id : JsVal) -> DocData? {
  match classify_id(id) {
    0 => ts.docs.get(id.as_string())
    1 => Some(find_doc(ts, @jsapi.editor_of_js(id).get_doc(), None))
    2 => Some(find_doc(ts, @jsapi.doc_of_js(id), None))
    _ => None
  }
}

///|
fn track_change(
  ts : TernServer,
  doc : Doc,
  from : Pos,
  to : Pos,
  text_length : Int32,
) -> Unit {
  let data = find_doc(ts, doc, None)
  match ts.cached_arg_hints {
    Some(arg_hints) if physical_equal(arg_hints.doc, doc) &&
      @selection.cmp(arg_hints.start, to) >= 0 => ts.cached_arg_hints = None
    _ => ()
  }
  let changed = match data.changed {
    Some(c) => c
    None => {
      let c = { from: from.line, to: from.line, }
      data.changed = Some(c)
      c
    }
  }
  let end = from.line + (text_length - 1)
  if from.line < changed.to {
    changed.to = changed.to - (to.line - end)
  }
  if end >= changed.to {
    changed.to = end + 1
  }
  if changed.from > from.line {
    changed.from = from.line
  }
  // The original then resends big documents after a timeout when
  // `change.to - changed.from > 100`, which compares a position object with a
  // number and so never holds.
}

///|
fn send_doc(ts : TernServer, doc : DocData) -> Unit {
  let file = obj([
    ("type", str("full")),
    ("name", str(doc.name)),
    ("text", doc_value(ts, doc)),
  ])
  ignore(
    ts.server.method_call(
      "request",
      @jsapi.js_array_of([
        obj([("files", @jsapi.js_array_of([file]))]),
        @jsapi.js_function(args => {
          let error = args.index(0)
          if error.truthy() {
            console_error(error)
          } else {
            doc.changed = None
          }
          JsVal::undefined()
        }),
      ]),
    ),
  )
}

// ---- Completion ----

///|
fn hint(ts : TernServer, cm : Editor, c : JsVal) -> Unit {
  let query = obj([
    ("type", str("completions")),
    ("types", JsVal::from_bool(true)),
    ("docs", JsVal::from_bool(true)),
    ("urls", JsVal::from_bool(true)),
  ])
  request(
    ts,
    cm,
    query,
    (error, data) => {
      if error.truthy() {
        return show_error(ts, cm, error)
      }
      let completions = []
      let mut after = ""
      let from = data.get("start")
      let to = data.get("end")
      let fp = pos_of(from)
      let tp = pos_of(to)
      if cm.get_range(Pos::new(fp.line, fp.ch - 2), fp) == "[\"" &&
        cm.get_range(tp, Pos::new(tp.line, tp.ch + 2)) != "\"]" {
        after = "\"]"
      }
      let list = data.get("completions")
      for i in 0..<list.length() {
        let completion = list.index(i)
        let mut class_name = type_to_icon(js_string_of(completion.get("type")))
        if data.get("guess").truthy() {
          class_name += " " + cls + "guess"
        }
        let name = js_string_of(completion.get("name"))
        let display = completion.get("displayName")
        completions.push(
          obj([
            ("text", str(name + after)),
            (
              "displayText",
              if display.truthy() {
                display
              } else {
                completion.get("name")
              },
            ),
            ("className", str(class_name)),
            ("data", completion),
          ]),
        )
      }
      let result = obj([
        ("from", from),
        ("to", to),
        ("list", @jsapi.js_array_of(completions)),
      ])
      let tooltip : Ref[Node?] = { val: None, }
      let remove_tip = @jsapi.js_function(_ => {
        remove(tooltip.val)
        JsVal::undefined()
      })
      js_on(result, "close", remove_tip)
      js_on(result, "update", remove_tip)
      js_on(
        result,
        "select",
        @jsapi.js_function(args => {
          remove(tooltip.val)
          let cur = args.index(0)
          let node = Node::from_jsval(args.index(1))
          let tip = ts.options.get("completionTip")
          let content = if tip.truthy() {
            tip.call1(cur.get("data"))
          } else {
            cur.get("data").get("doc")
          }
          if content.truthy() {
            let (px, py) = page_offset()
            let parent = node.parent_node().unwrap()
            tooltip.val = Some(
              make_tooltip(
                bounding_rect(parent).get("right").as_double() + px,
                bounding_rect(node).get("top").as_double() + py,
                content,
                cm,
                Some(cls + "hint-doc"),
              ),
            )
          }
          JsVal::undefined()
        }),
      )
      ignore(c.call1(result))
    },
    JsVal::undefined(),
  )
}

///|
let fn_re : RegExp = RegExp::new("^fn\\(")

///|
let array_re : RegExp = RegExp::new("^\\[")

///|
fn type_to_icon(type_ : String) -> String {
  let suffix = if type_ == "?" {
    "unknown"
  } else if type_ == "number" || type_ == "string" || type_ == "bool" {
    type_
  } else if fn_re.matches(type_) {
    "fn"
  } else if array_re.matches(type_) {
    "array"
  } else {
    "object"
  }
  cls + "completion " + cls + "completion-" + suffix
}

// ---- Type queries ----

///|
fn show_context_info(
  ts : TernServer,
  cm : Editor,
  pos : JsVal,
  query_name : String,
  c : JsVal,
) -> Unit {
  request(
    ts,
    cm,
    str(query_name),
    (error, data) => {
      if error.truthy() {
        return show_error(ts, cm, error)
      }
      let type_tip = ts.options.get("typeTip")
      let tip = if type_tip.truthy() {
        type_tip.call1(data)
      } else {
        let t = data.get("type")
        let tip = elt("span", None, [
          elt("strong", None, [if t.truthy() { t } else { str("not found") }]).to_jsval(),
        ])
        let doc = data.get("doc")
        if doc.truthy() {
          ignore(tip.append_child(text_node(" \u{2014} " + js_string_of(doc))))
        }
        let url = data.get("url")
        if url.truthy() {
          ignore(tip.append_child(text_node(" ")))
          let child = tip.append_child(elt("a", None, [str("[docs]")]))
          child.set_prop("href", url)
          child.set_prop("target", str("_blank"))
        }
        tip.to_jsval()
      }
      temp_tooltip(cm, tip, ts)
      if c.truthy() {
        ignore(c.call0())
      }
    },
    pos,
  )
}

// ---- Maintaining argument hints ----

///|
fn update_arg_hints(ts : TernServer, cm : Editor) -> Unit {
  close_arg_hints(ts)
  if cm.something_selected() {
    return
  }
  let state = cm.get_token_at(cm.get_cursor()).state()
  let (mode, inner) = @mode.inner_mode(cm.get_mode(), state)
  if mode.name != "javascript" {
    return
  }
  let (arg_pos, column) = match inner.get("lexical") {
    { "info": String("call"), "column": Number(col, ..), .. } as lex => {
      let p = match lex {
        { "pos": Number(p, ..), .. } => p.to_int()
        _ => 0
      }
      (p, col.to_int())
    }
    _ => return
  }
  let tab_size = cm.options().tab_size
  let mut line = cm.get_cursor().line
  let e = if line - 9 > 0 { line - 9 } else { 0 }
  let mut found = false
  let mut ch = 0
  while line >= e {
    let s = line_text(cm.get_doc(), line)
    let mut extra = 0
    let mut pos = 0
    while true {
      let tab = @js.str_index_of(s, "\t", pos)
      if tab == -1 {
        break
      }
      extra += tab_size - (tab + extra) % tab_size - 1
      pos = tab + 1
    }
    ch = column - extra
    if @js.str_char_at(s, ch) == "(" {
      found = true
      break
    }
    line -= 1
  }
  if !found {
    return
  }
  let start = Pos::new(line, ch)
  match ts.cached_arg_hints {
    Some(cache) if physical_equal(cache.doc, cm.get_doc()) &&
      @selection.cmp(start, cache.start) == 0 =>
      return show_arg_hints(ts, cm, arg_pos)
    _ => ()
  }
  request(
    ts,
    cm,
    obj([
      ("type", str("type")),
      ("preferFunction", JsVal::from_bool(true)),
      ("end", pos_js(start)),
    ]),
    (error, data) => {
      let t = if error.truthy() { JsVal::undefined() } else { data.get("type") }
      if !t.truthy() || !fn_re.matches(js_string_of(t)) {
        return
      }
      ts.cached_arg_hints = Some({
        start,
        type_: parse_fn_type(js_string_of(t)),
        name: or3(data.get("exprName"), data.get("name"), str("fn")),
        guess: data.get("guess"),
        doc: cm.get_doc(),
      })
      show_arg_hints(ts, cm, arg_pos)
    },
    JsVal::undefined(),
  )
}

///|
fn show_arg_hints(ts : TernServer, cm : Editor, pos : Int32) -> Unit {
  close_arg_hints(ts)
  let cache = ts.cached_arg_hints.unwrap()
  let tp = cache.type_
  let tip = elt(
    "span",
    if cache.guess.truthy() {
      Some(cls + "fhint-guess")
    } else {
      None
    },
    [elt("span", Some(cls + "fname"), [cache.name]).to_jsval(), str("(")],
  )
  for i, arg in tp.args {
    if i > 0 {
      ignore(tip.append_child(text_node(", ")))
    }
    ignore(
      tip.append_child(
        elt(
          "span",
          Some(
            cls +
            "farg" +
            (if i == pos { " " + cls + "farg-current" } else { "" }),
          ),
          [str(arg.name.unwrap_or("?"))],
        ),
      ),
    )
    if arg.type_ != "?" {
      ignore(tip.append_child(text_node(":\u{a0}")))
      ignore(
        tip.append_child(elt("span", Some(cls + "type"), [str(arg.type_)])),
      )
    }
  }
  let rettype = match tp.rettype {
    Some(r) if r != "" => Some(r)
    _ => None
  }
  ignore(
    tip.append_child(
      text_node(if rettype is Some(_) { ") ->\u{a0}" } else { ")" }),
    ),
  )
  match rettype {
    Some(r) =>
      ignore(tip.append_child(elt("span", Some(cls + "type"), [str(r)])))
    None => ()
  }
  let place = cm.cursor_coords(mode="page")
  let tooltip : Tooltip = {
    node: make_tooltip(
      place.right + 1.0,
      place.bottom,
      tip.to_jsval(),
      cm,
      None,
    ),
    clear: None,
  }
  ts.active_arg_hints = Some(tooltip)
  ignore(
    @js.set_timeout(
      () => {
        tooltip.clear = Some(
          on_editor_activity(cm, () => {
            match ts.active_arg_hints {
              Some(t) if physical_equal(t, tooltip) => close_arg_hints(ts)
              _ => ()
            }
          }),
        )
      },
      20,
    ),
  )
}

///|
let open_re : RegExp = RegExp::new("[{\\[\\(]")

///|
let close_re : RegExp = RegExp::new("[}\\]\\)]")

///|
let arg_end_re : RegExp = RegExp::new("[\\),]")

///|
let arg_name_re : RegExp = RegExp::new("^([^, \\(\\[\\{]+): ")

///|
let rettype_re : RegExp = RegExp::new("^\\) -> (.*)$")

///|
fn parse_fn_type(text : String) -> FnType {
  let args = []
  let mut pos = 3
  let skip_matching = (upto : RegExp) => {
    let mut depth = 0
    let start = pos
    // (The original loops forever on unbalanced input; stop at the end.)
    while pos <= text.length() {
      let next = @js.str_char_at(text, pos)
      if upto.matches(next) && depth == 0 {
        break
      }
      if open_re.matches(next) {
        depth += 1
      } else if close_re.matches(next) {
        depth -= 1
      }
      pos += 1
    }
    @js.str_slice(text, start, pos)
  }
  if @js.str_char_at(text, pos) != ")" {
    while true {
      let name = match
        arg_name_re.exec(@js.str_slice(text, pos, text.length())) {
        Some(m) => {
          pos += m.text().length()
          m.group(1)
        }
        None => None
      }
      args.push({ name, type_: skip_matching(arg_end_re), })
      if @js.str_char_at(text, pos) == ")" || pos >= text.length() {
        break
      }
      pos += 2
    }
  }
  let rettype = match rettype_re.exec(@js.str_slice(text, pos, text.length())) {
    Some(m) => m.group(1)
    None => None
  }
  { args, rettype, }
}

// ---- Moving to the definition of something ----

///|
fn jump_to_def(ts : TernServer, cm : Editor) -> Unit {
  let inner = (var_name : JsVal) => {
    let req = obj([
      ("type", str("definition")),
      ("variable", if var_name.truthy() { var_name } else { JsVal::null() }),
    ])
    let doc = find_doc(ts, cm.get_doc(), None)
    ignore(
      ts.server.method_call(
        "request",
        @jsapi.js_array_of([
          build_request(ts, doc, req, JsVal::undefined()),
          @jsapi.js_function(args => {
            let error = args.index(0)
            let data = args.index(1)
            if error.truthy() {
              show_error(ts, cm, error)
              return JsVal::undefined()
            }
            let file = data.get("file")
            if !file.truthy() && data.get("url").truthy() {
              window_open(data.get("url"))
              return JsVal::undefined()
            }
            if file.truthy() {
              match ts.docs.get(js_string_of(file)) {
                Some(local_doc) =>
                  match find_context(local_doc.doc, data) {
                    Some((start, end)) => {
                      ts.jump_stack.push(
                        obj([
                          ("file", str(doc.name)),
                          ("start", pos_js(cm.get_cursor(which="from"))),
                          ("end", pos_js(cm.get_cursor(which="to"))),
                        ]),
                      )
                      move_to(ts, doc, local_doc, start, end)
                      return JsVal::undefined()
                    }
                    None => ()
                  }
                None => ()
              }
            }
            show_error(ts, cm, str("Could not find a definition."))
            JsVal::undefined()
          }),
        ]),
      ),
    )
  }
  if !at_interesting_expression(cm) {
    dialog(cm, "Jump to variable", name => if name != "" { inner(str(name)) })
  } else {
    inner(JsVal::undefined())
  }
}

///|
fn jump_back(ts : TernServer, cm : Editor) -> Unit {
  let n = ts.jump_stack.length()
  if n == 0 {
    return
  }
  let pos = ts.jump_stack.method_call("pop", JsVal::array())
  match ts.docs.get(js_string_of(pos.get("file"))) {
    Some(doc) =>
      move_to(
        ts,
        find_doc(ts, cm.get_doc(), None),
        doc,
        pos_of(pos.get("start")),
        pos_of(pos.get("end")),
      )
    None => ()
  }
}

///|
fn move_to(
  ts : TernServer,
  cur_doc : DocData,
  doc : DocData,
  start : Pos,
  end : Pos,
) -> Unit {
  doc.doc.set_selection(start, head=end)
  let switch_to = ts.options.get("switchToDoc")
  if !physical_equal(cur_doc, doc) && switch_to.truthy() {
    close_arg_hints(ts)
    ignore(switch_to.call2(str(doc.name), @jsapi.doc_to_js(doc.doc)))
  }
}

///|
fn abs(n : Int32) -> Int32 {
  if n < 0 {
    -n
  } else {
    n
  }
}

///|
/// The {line,ch} representation of positions makes this rather awkward.
fn find_context(doc : Doc, data : JsVal) -> (Pos, Pos)? {
  let context = js_string_of(data.get("context"))
  let before = @js.str_split(
    @js.str_slice(context, 0, data.get("contextOffset").as_int()),
    "\n",
  )
  let data_start = pos_of(data.get("start"))
  let data_end = pos_of(data.get("end"))
  let start_line = data_start.line - (before.length() - 1)
  let start = Pos::new(
    start_line,
    (if before.length() == 1 {
      data_start.ch
    } else {
      line_text(doc, start_line).length()
    }) -
    before[0].length(),
  )
  let first = line_text(doc, start_line)
  let mut text = @js.str_slice(first, start.ch, first.length())
  let mut cur = start_line + 1
  while cur < doc.line_count() && text.length() < context.length() {
    text += "\n" + line_text(doc, cur)
    cur += 1
  }
  if @js.str_slice(text, 0, context.length()) == context {
    return Some((data_start, data_end))
  }
  let cursor = @search.SearchCursor::new(doc, Text(context, case_fold=false))
  let mut nearest : Pos? = None
  let mut nearest_dist = 2147483647
  while cursor.find_next() {
    let from = cursor.from().unwrap()
    let mut dist = abs(from.line - start.line) * 10000
    if dist == 0 {
      dist = abs(from.ch - start.ch)
    }
    if dist < nearest_dist {
      nearest = Some(from)
      nearest_dist = dist
    }
  }
  guard nearest is Some(nearest) else { return None }
  let nearest = if before.length() == 1 {
    Pos::new(nearest.line, nearest.ch + before[0].length())
  } else {
    Pos::new(
      nearest.line + (before.length() - 1),
      before[before.length() - 1].length(),
    )
  }
  let end = if data_start.line == data_end.line {
    Pos::new(nearest.line, nearest.ch + (data_end.ch - data_start.ch))
  } else {
    Pos::new(nearest.line + (data_end.line - data_start.line), data_end.ch)
  }
  Some((nearest, end))
}

///|
let interesting_re : RegExp = RegExp::new("[\\w)\\]]")

///|
fn at_interesting_expression(cm : Editor) -> Bool {
  let pos = cm.get_cursor(which="end")
  let tok = cm.get_token_at(pos)
  if tok.start() < pos.ch && tok.type_() == Some("comment") {
    return false
  }
  let line = line_text(cm.get_doc(), pos.line)
  interesting_re.matches(
    @js.str_slice(line, if pos.ch - 1 > 0 { pos.ch - 1 } else { 0 }, pos.ch + 1),
  )
}

// ---- Variable renaming ----

///|
let word_re : RegExp = RegExp::new("\\w")

///|
fn rename(ts : TernServer, cm : Editor) -> Unit {
  let token = cm.get_token_at(cm.get_cursor())
  if !word_re.matches(token.string()) {
    return show_error(ts, cm, str("Not at a variable"))
  }
  dialog(cm, "New name for " + token.string(), new_name => {
    request(
      ts,
      cm,
      obj([
        ("type", str("rename")),
        ("newName", str(new_name)),
        ("fullDocs", JsVal::from_bool(true)),
      ]),
      (error, data) => {
        if error.truthy() {
          return show_error(ts, cm, error)
        }
        apply_changes(ts, data.get("changes"))
      },
      JsVal::undefined(),
    )
  })
}

///|
fn select_name(ts : TernServer, cm : Editor) -> Unit {
  let name = find_doc(ts, cm.get_doc(), None).name
  request(
    ts,
    cm,
    obj([("type", str("refs"))]),
    (error, data) => {
      if error.truthy() {
        return show_error(ts, cm, error)
      }
      let ranges = []
      let mut cur = 0
      let cur_pos = cm.get_cursor()
      let refs = data.get("refs")
      for i in 0..<refs.length() {
        let ref_ = refs.index(i)
        if js_string_of(ref_.get("file")) == name {
          let start = pos_of(ref_.get("start"))
          let end = pos_of(ref_.get("end"))
          ranges.push(@selection.Range::new(start, end))
          if @selection.cmp(cur_pos, start) >= 0 &&
            @selection.cmp(cur_pos, end) <= 0 {
            cur = ranges.length() - 1
          }
        }
      }
      cm.set_selections(ranges, primary=cur)
    },
    JsVal::undefined(),
  )
}

///|
let next_change_orig : Ref[Int32] = { val: 0, }

///|
fn apply_changes(ts : TernServer, changes : JsVal) -> Unit {
  let per_file : Map[String, Array[JsVal]] = Map([])
  for i in 0..<changes.length() {
    let ch = changes.index(i)
    let file = js_string_of(ch.get("file"))
    match per_file.get(file) {
      Some(a) => a.push(ch)
      None => per_file[file] = [ch]
    }
  }
  for file, chs in per_file {
    guard ts.docs.get(file) is Some(known) else { continue }
    // A stable sort, latest start first.
    let sorted : Array[JsVal] = []
    for ch in chs {
      let p = pos_of(ch.get("start"))
      let mut j = sorted.length()
      while j > 0 && @selection.cmp(pos_of(sorted[j - 1].get("start")), p) < 0 {
        j -= 1
      }
      sorted.insert(j, ch)
    }
    next_change_orig.val += 1
    let origin = "*rename" + next_change_orig.val.to_string()
    for ch in sorted {
      known.doc.replace_range(
        js_string_of(ch.get("text")),
        pos_of(ch.get("start")),
        to=pos_of(ch.get("end")),
        origin~,
      )
    }
  }
}

// ---- Generic request-building helper ----

///|
fn build_request(
  ts : TernServer,
  doc : DocData,
  query : JsVal,
  pos : JsVal,
) -> JsVal {
  let files = []
  let allow_fragments = !opt(query, "fullDocs").truthy()
  if !allow_fragments {
    query.delete("fullDocs")
  }
  let query = if query.is_string() { obj([("type", query)]) } else { query }
  query.set("lineCharPositions", JsVal::from_bool(true))
  if query.get("end").is_nullish() {
    query.set(
      "end",
      if pos.truthy() {
        pos
      } else {
        pos_js(doc.doc.get_cursor(which="end"))
      },
    )
    if doc.doc.something_selected() {
      query.set("start", pos_js(doc.doc.get_cursor(which="start")))
    }
  }
  let start_pos = if query.get("start").truthy() {
    query.get("start")
  } else {
    query.get("end")
  }
  match doc.changed {
    Some(changed) =>
      if doc.doc.line_count() > big_doc &&
        changed.to - changed.from < 100 &&
        changed.from <= line_of(start_pos) &&
        changed.to > line_of(query.get("end")) {
        let fragment = get_fragment_around(doc, start_pos, query.get("end"))
        files.push(fragment)
        query.set("file", str("#0"))
        let offset_lines = fragment.get("offsetLines").as_double()
        let start = query.get("start")
        if !start.is_nullish() {
          // (Sic: the original adds the offset here.)
          query.set(
            "start",
            js_pos(
              JsVal::from_double(start.get("line").as_double() + offset_lines),
              start.get("ch"),
            ),
          )
        }
        let end = query.get("end")
        query.set(
          "end",
          js_pos(
            JsVal::from_double(end.get("line").as_double() - offset_lines),
            end.get("ch"),
          ),
        )
      } else {
        files.push(
          obj([
            ("type", str("full")),
            ("name", str(doc.name)),
            ("text", doc_value(ts, doc)),
          ]),
        )
        query.set("file", str(doc.name))
        doc.changed = None
      }
    None => query.set("file", str(doc.name))
  }
  for _, cur in ts.docs {
    if cur.changed is Some(_) && !physical_equal(cur, doc) {
      files.push(
        obj([
          ("type", str("full")),
          ("name", str(cur.name)),
          ("text", doc_value(ts, cur)),
        ]),
      )
      cur.changed = None
    }
  }
  obj([("query", query), ("files", @jsapi.js_array_of(files))])
}

///|
let function_re : RegExp = RegExp::new("\\bfunction\\b")

///|
fn get_fragment_around(data : DocData, start : JsVal, end : JsVal) -> JsVal {
  let doc = data.doc
  let tab_size = 4
  let mut min_indent : Int32? = None
  let mut min_line : Int32? = None
  let p0 = line_of(start) - 1
  let min = if p0 - 50 > 0 { p0 - 50 } else { 0 }
  for p = p0; p >= min; p = p - 1 {
    let line = line_text(doc, p)
    let fn_ = function_re.search(line)
    if fn_ < 0 {
      continue
    }
    let indent = @mode.count_column(line, tab_size)
    match min_indent {
      Some(mi) if mi <= indent => continue
      _ => ()
    }
    min_indent = Some(indent)
    min_line = Some(p)
  }
  let min_line = min_line.unwrap_or(min)
  let end_line_nr = line_of(end)
  let max = if doc.last_line() < end_line_nr + 20 {
    doc.last_line()
  } else {
    end_line_nr + 20
  }
  let mut end_line = max
  match min_indent {
    Some(mi) if mi !=
      @mode.count_column(line_text(doc, line_of(start)), tab_size) => {
      end_line = end_line_nr + 1
      while end_line < max {
        let indent = @mode.count_column(line_text(doc, end_line), tab_size)
        if indent <= mi {
          break
        }
        end_line += 1
      }
    }
    _ => ()
  }
  let from = Pos::new(min_line, 0)
  obj([
    ("type", str("part")),
    ("name", str(data.name)),
    ("offsetLines", JsVal::from_int(from.line)),
    (
      "text",
      str(
        doc.get_range(
          from,
          Pos::new(end_line, if end_line_nr == end_line { 1 << 30 } else { 0 }),
        ),
      ),
    ),
  ])
}

// ---- Generic utilities ----

///|
fn dialog(cm : Editor, text : String, f : (String) -> Unit) -> Unit {
  let fragment = @js.create_fragment(@js.document())
  ignore(fragment.append_child(text_node(text + ": ")))
  let input = @js.create_element(@js.document(), "input")
  input.set_prop("type", str("text"))
  ignore(fragment.append_child(input))
  ignore(@dialog.open_dialog(cm, Element(fragment), (v, _) => f(v)))
}

// ---- Tooltips ----

///|
let tooltip_key : String = "ternTooltip"

///|
fn temp_tooltip(cm : Editor, content : JsVal, ts : TernServer) -> Unit {
  match cm.state().ext().get(tooltip_key) {
    Some(t) => remove(Some(Node::from_jsval(t)))
    None => ()
  }
  let where_ = cm.cursor_coords()
  let tip = make_tooltip(where_.right + 1.0, where_.bottom, content, cm, None)
  cm.state().ext()[tooltip_key] = tip.to_jsval()
  let mouse_on_tip : Ref[Bool] = { val: false, }
  let old : Ref[Bool] = { val: false, }
  let clear_activity : Ref[() -> Unit] = { val: () => (), }
  let clear = () => {
    cm.state().ext().remove(tooltip_key)
    if tip.parent_node() is Some(_) {
      fade_out(tip)
    }
    (clear_activity.val)()
  }
  let maybe_clear = () => {
    old.val = true
    if !mouse_on_tip.val {
      clear()
    }
  }
  tip.add_event_listener("mousemove", _ => mouse_on_tip.val = true)
  tip.add_event_listener("mouseout", e => {
    let related = related_target(e)
    if !related.truthy() || !tip.contains_node(Node::from_jsval(related)) {
      if old.val {
        clear()
      } else {
        mouse_on_tip.val = false
      }
    }
  })
  let delay = ts.options.get("hintDelay")
  ignore(
    @js.set_timeout(
      maybe_clear,
      if delay.truthy() {
        delay.as_int()
      } else {
        1700
      },
    ),
  )
  clear_activity.val = on_editor_activity(cm, clear)
}

///|
fn on_editor_activity(cm : Editor, f : () -> Unit) -> () -> Unit {
  let h : Handler = _ => f()
  let events = ["cursorActivity", "blur", "scroll", "setDoc"]
  for e in events {
    ignore(cm.on(e, h))
  }
  () => {
    for e in events {
      cm.off(e, h)
    }
  }
}

///|
fn make_tooltip(
  x : Double,
  y : Double,
  content : JsVal,
  cm : Editor,
  class_name : String?,
) -> Node {
  let mut x = x
  let node = elt(
    "div",
    Some(cls + "tooltip" + " " + class_name.unwrap_or("")),
    [content],
  )
  node.set_style("left", num_str(x) + "px")
  node.set_style("top", num_str(y) + "px")
  let container = opt(@jsapi.js_option(cm, "hintOptions"), "container")
  let container = if container.truthy() {
    Node::from_jsval(container)
  } else {
    @js.document().body().unwrap()
  }
  ignore(container.append_child(node))
  let pos = cm.cursor_coords()
  let win_w = @js.window().inner_width()
  let win_h = @js.window().inner_height()
  let mut box_ = bounding_rect(node)
  let hints = query_selector(".CodeMirror-hints")
  let overlap_y = box_.get("bottom").as_double() - win_h
  let mut overlap_x = box_.get("right").as_double() - win_w
  if hints.truthy() && overlap_x > 0.0 {
    node.set_style("left", "0")
    box_ = bounding_rect(node)
    x = x - hints.get("offsetWidth").as_double() - box_.get("width").as_double()
    node.set_style("left", num_str(x) + "px")
    overlap_x = box_.get("right").as_double() - win_w
  }
  let b_top = box_.get("top").as_double()
  let b_bottom = box_.get("bottom").as_double()
  let b_left = box_.get("left").as_double()
  let b_right = box_.get("right").as_double()
  if overlap_y > 0.0 {
    let height = b_bottom - b_top
    let cur_top = pos.top - (pos.bottom - b_top)
    if cur_top - height > 0.0 { // Fits above cursor
      node.set_style("top", num_str(pos.top - height) + "px")
    } else if height > win_h {
      node.set_style("height", num_str(win_h - 5.0) + "px")
      node.set_style("top", num_str(pos.bottom - b_top) + "px")
    }
  }
  if overlap_x > 0.0 {
    if b_right - b_left > win_w {
      node.set_style("width", num_str(win_w - 5.0) + "px")
      overlap_x -= b_right - b_left - win_w
    }
    node.set_style("left", num_str(x - overlap_x) + "px")
  }
  node
}

///|
fn fade_out(tooltip : Node) -> Unit {
  tooltip.set_style("opacity", "0")
  ignore(@js.set_timeout(() => remove(Some(tooltip)), 1100))
}

///|
fn show_error(ts : TernServer, cm : Editor, msg : JsVal) -> Unit {
  let f = ts.options.get("showError")
  if f.truthy() {
    ignore(f.call2(@jsapi.editor_to_js(cm), msg))
  } else {
    temp_tooltip(cm, str(js_string_of(msg)), ts)
  }
}

///|
fn close_arg_hints(ts : TernServer) -> Unit {
  match ts.active_arg_hints {
    Some(t) => {
      match t.clear {
        Some(c) => c()
        None => ()
      }
      remove(Some(t.node))
      ts.active_arg_hints = None
    }
    None => ()
  }
}

///|
fn doc_value(ts : TernServer, doc : DocData) -> JsVal {
  let val = str(doc.doc.get_value())
  let filter = ts.options.get("fileFilter")
  if filter.truthy() {
    filter.call3(val, str(doc.name), @jsapi.doc_to_js(doc.doc))
  } else {
    val
  }
}

// ---- Worker wrapper ----

///|
fn worker_server(ts : TernServer) -> JsVal {
  let worker = new_worker(ts.options.get("workerScript"))
  ts.worker = worker
  ignore(
    worker.method_call(
      "postMessage",
      @jsapi.js_array_of([
        obj([
          ("type", str("init")),
          ("defs", ts.options.get("defs")),
          ("plugins", ts.options.get("plugins")),
          ("scripts", ts.options.get("workerDeps")),
        ]),
      ]),
    ),
  )
  let mut msg_id = 0
  let pending : Map[Int32, JsVal] = Map([])
  let send = (data : JsVal, c : JsVal?) => {
    match c {
      Some(c) => {
        msg_id += 1
        data.set("id", JsVal::from_int(msg_id))
        pending[msg_id] = c
      }
      None => ()
    }
    ignore(worker.method_call("postMessage", @jsapi.js_array_of([data])))
  }
  worker.set(
    "onmessage",
    @jsapi.js_function(args => {
      let data = args.index(0).get("data")
      let ty = data.get("type")
      if ty.is_string() && ty.as_string() == "getFile" {
        // (As in the original, the file's text arrives as `err`.)
        get_file(
          ts,
          js_string_of(data.get("name")),
          @jsapi.js_function(a => {
            send(
              obj([
                ("type", str("getFile")),
                ("err", str(js_string_of(a.index(0)))),
                ("text", a.index(1)),
                ("id", data.get("id")),
              ]),
              None,
            )
            JsVal::undefined()
          }),
        )
      } else if ty.is_string() && ty.as_string() == "debug" {
        console_log(data.get("message"))
      } else if data.get("id").truthy() {
        let id = data.get("id").as_int()
        match pending.get(id) {
          Some(c) => {
            ignore(c.call2(data.get("err"), data.get("body")))
            pending.remove(id)
          }
          None => ()
        }
      }
      JsVal::undefined()
    }),
  )
  worker.set(
    "onerror",
    @jsapi.js_function(args => {
      for _, c in pending {
        ignore(c.call1(args.index(0)))
      }
      pending.clear()
      JsVal::undefined()
    }),
  )
  obj([
    (
      "addFile",
      @jsapi.js_function(a => {
        send(
          obj([("type", str("add")), ("name", a.index(0)), ("text", a.index(1))]),
          None,
        )
        JsVal::undefined()
      }),
    ),
    (
      "delFile",
      @jsapi.js_function(a => {
        send(obj([("type", str("del")), ("name", a.index(0))]), None)
        JsVal::undefined()
      }),
    ),
    (
      "request",
      @jsapi.js_function(a => {
        send(
          obj([("type", str("req")), ("body", a.index(0))]),
          Some(a.index(1)),
        )
        JsVal::undefined()
      }),
    ),
  ])
}
