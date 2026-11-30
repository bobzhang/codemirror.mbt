// JS facade: `CodeMirror.TernServer`.

///|
extern "js" fn define_getter(o : JsVal, name : String, f : () -> JsVal) -> Unit =
  #|(o, name, f) => Object.defineProperty(o, name, {get: f, enumerable: true, configurable: true})

///|
fn doc_data_to_js(data : DocData) -> JsVal {
  let o = JsVal::object()
  o.set("doc", @jsapi.doc_to_js(data.doc))
  o.set("name", str(data.name))
  define_getter(o, "changed", () => {
    match data.changed {
      Some(c) =>
        obj([("from", JsVal::from_int(c.from)), ("to", JsVal::from_int(c.to))])
      None => JsVal::null()
    }
  })
  o
}

///|
fn fn_type_to_js(t : FnType) -> JsVal {
  obj([
    (
      "args",
      @jsapi.js_array_of(
        t.args.map(a => {
          obj([
            (
              "name",
              match a.name {
                Some(n) => str(n)
                None => JsVal::null()
              },
            ),
            ("type", str(a.type_)),
          ])
        }),
      ),
    ),
    (
      "rettype",
      match t.rettype {
        Some(r) => str(r)
        None => JsVal::null()
      },
    ),
  ])
}

///|
fn server_of(self_ : JsVal) -> TernServer {
  self_.get("__mb").unsafe_cast()
}

///|
fn ed(v : JsVal) -> Editor {
  @jsapi.editor_of_js(v)
}

///|
fn init_server(self_ : JsVal, options : JsVal) -> Unit {
  let ts = TernServer::new(options)
  self_.set_hidden("__mb", JsVal::wrap(ts))
  self_.set("options", ts.options)
  define_getter(self_, "server", () => ts.server)
  define_getter(self_, "worker", () => ts.worker)
  define_getter(self_, "docs", () => {
    let o = null_proto_object()
    for name, d in ts.docs {
      o.set(name, d.js)
    }
    o
  })
  self_.set(
    "trackChange",
    @jsapi.js_function(args => {
      let change = args.index(1)
      track_change(
        ts,
        @jsapi.doc_of_js(args.index(0)),
        pos_of(change.get("from")),
        pos_of(change.get("to")),
        change.get("text").length(),
      )
      JsVal::undefined()
    }),
  )
  define_getter(self_, "cachedArgHints", () => {
    match ts.cached_arg_hints {
      Some(c) =>
        obj([
          ("start", pos_js(c.start)),
          ("type", fn_type_to_js(c.type_)),
          ("name", c.name),
          ("guess", c.guess),
          ("doc", @jsapi.doc_to_js(c.doc)),
        ])
      None => JsVal::null()
    }
  })
  define_getter(self_, "activeArgHints", () => {
    match ts.active_arg_hints {
      Some(t) => t.node.to_jsval()
      None => JsVal::null()
    }
  })
  self_.set("jumpStack", ts.jump_stack)
  self_.set("getHint", ts.get_hint)
}

///|
extern "js" fn make_constructor(init : (JsVal, JsVal) -> Unit) -> JsVal =
  #|(init) => function TernServer(options) { init(this, options) }

///|
fn def_method(
  proto : JsVal,
  name : String,
  f : (TernServer, JsVal) -> JsVal,
) -> Unit {
  proto.set(name, @jsapi.js_method((self_, args) => f(server_of(self_), args)))
}

///|
fn init {
  @jsapi.register_installer(cm => {
    let ctor = make_constructor(init_server)
    let proto = ctor.get("prototype")
    let undef = JsVal::undefined()
    def_method(proto, "addDoc", (ts, a) => {
      add_doc(ts, js_string_of(a.index(0)), @jsapi.doc_of_js(a.index(1))).js
    })
    def_method(proto, "delDoc", (ts, a) => {
      del_doc(ts, a.index(0))
      undef
    })
    def_method(proto, "hideDoc", (ts, a) => {
      hide_doc(ts, a.index(0))
      undef
    })
    def_method(proto, "complete", (ts, a) => {
      complete(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "showType", (ts, a) => {
      show_context_info(ts, ed(a.index(0)), a.index(1), "type", a.index(2))
      undef
    })
    def_method(proto, "showDocs", (ts, a) => {
      show_context_info(
        ts,
        ed(a.index(0)),
        a.index(1),
        "documentation",
        a.index(2),
      )
      undef
    })
    def_method(proto, "updateArgHints", (ts, a) => {
      update_arg_hints(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "jumpToDef", (ts, a) => {
      jump_to_def(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "jumpBack", (ts, a) => {
      jump_back(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "rename", (ts, a) => {
      rename(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "selectName", (ts, a) => {
      select_name(ts, ed(a.index(0)))
      undef
    })
    def_method(proto, "request", (ts, a) => {
      let c = a.index(2)
      request(
        ts,
        ed(a.index(0)),
        a.index(1),
        (error, data) => ignore(c.call2(error, data)),
        a.index(3),
      )
      undef
    })
    def_method(proto, "destroy", (ts, _) => {
      destroy(ts)
      undef
    })
    cm.set("TernServer", ctor)
  })
}
