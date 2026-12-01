// The bridge: MoonBit functions called from the JavaScript API glue.

///|
priv struct BridgeBuilder {
  obj : JsVal
}

///|
fn BridgeBuilder::add(self : BridgeBuilder, name : String, f : JsVal) -> Unit {
  self.obj.set(name, f)
}

///|
fn w0(f : () -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w1(f : (JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w2(f : (JsVal, JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w3(f : (JsVal, JsVal, JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w4(f : (JsVal, JsVal, JsVal, JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w5(f : (JsVal, JsVal, JsVal, JsVal, JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn w6(f : (JsVal, JsVal, JsVal, JsVal, JsVal, JsVal) -> JsVal) -> JsVal {
  JsVal::wrap(f)
}

///|
fn unit() -> JsVal {
  JsVal::undefined()
}

///|
fn line_ref_of(n : JsVal, handle : JsVal) -> @core.LineRef {
  if n.is_number() {
    Num(n.as_int())
  } else {
    Handle(line_of(handle))
  }
}

///|
fn mark_options_of(o : JsVal) -> @core.MarkOptions {
  let b = (k : String, d : Bool) => {
    let v = o.get(k)
    if v.is_nullish() {
      d
    } else {
      v.truthy()
    }
  }
  let ob = (k : String) => {
    let v = o.get(k)
    if v.is_nullish() {
      None
    } else {
      Some(v.truthy())
    }
  }
  let attrs = o.get("attributes")
  let rw = o.get("replacedWith")
  @core.MarkOptions::new(
    class_name?=opt_str_of(o.get("className")),
    css?=opt_str_of(o.get("css")),
    start_style?=opt_str_of(o.get("startStyle")),
    end_style?=opt_str_of(o.get("endStyle")),
    title?=opt_str_of(o.get("title")),
    attributes?=if attrs.is_nullish() {
      None
    } else {
      let m = Map([])
      for k in attrs.keys() {
        m[k] = attrs.get(k).as_string()
      }
      Some(m)
    },
    inclusive_left=b("inclusiveLeft", false),
    inclusive_right=b("inclusiveRight", false),
    select_left?=ob("selectLeft"),
    select_right?=ob("selectRight"),
    is_atomic=b("atomic", false),
    collapsed=b("collapsed", false),
    clear_on_enter=b("clearOnEnter", false),
    clear_when_empty=b("clearWhenEmpty", true),
    replaced_with?=if rw.is_nullish() {
      None
    } else {
      Some(@js.Node::from_jsval(rw))
    },
    handle_mouse_events=b("handleMouseEvents", false),
    read_only=b("readOnly", false),
    add_to_history=b("addToHistory", false),
    shared=b("shared", false),
    insert_left=b("insertLeft", false),
  )
}

///|
fn markers_to(ms : Array[@core.TextMarker]) -> JsVal {
  js_array(ms.map(marker_to))
}

///|
fn opt_line_to(l : @core.Line?) -> JsVal {
  match l {
    Some(l) => line_to(l)
    None => JsVal::null()
  }
}

///|
fn hist_events_to(evs : Array[@core.HistEvent]) -> JsVal {
  js_array(
    evs.map(e => {
      match e {
        Sel(s) => {
          let o = JsVal::object()
          o.set("ranges", js_array(s.ranges().map(range_to)))
          o.set("primIndex", js_int(s.prim_index()))
          o
        }
        Changes(c) => {
          let o = JsVal::object()
          o.set(
            "changes",
            js_array(
              c
              .changes()
              .map(ch => {
                let x = JsVal::object()
                x.set("from", pos_to(ch.from()))
                x.set("to", pos_to(ch.to()))
                x.set("text", js_str_array(ch.text()))
                if !ch.view_edits.is_empty() {
                  let views = []
                  for id, edit in ch.view_edits {
                    let view = JsVal::object()
                    view.set("id", js_str(id))
                    view.set("fromCh", js_int(edit.from_ch))
                    view.set("toCh", js_int(edit.to_ch))
                    view.set("text", js_str_array(edit.text))
                    views.push(view)
                  }
                  x.set("views", js_array(views))
                }
                if ch.full {
                  x.set("full", js_bool(true))
                }
                x
              }),
            ),
          )
          o
        }
      }
    }),
  )
}

///|
fn hist_events_of(v : JsVal) -> Array[@core.HistEvent] {
  Array::makei(v.length(), i => {
    let e = v.index(i)
    if !e.get("ranges").is_nullish() {
      let p = e.get("primIndex")
      Sel(
        @core.Selection::from_ranges(
          ranges_of(e.get("ranges")),
          if p.is_number() {
            p.as_int()
          } else {
            0
          },
        ),
      )
    } else {
      let cs = e.get("changes")
      Changes(
        @core.ChangeEvent::new(
          Array::makei(cs.length(), k => {
            let c = cs.index(k)
            let views = c.get("views")
            let view_edits = Map([])
            if views.is_array() {
              for i in 0..<views.length() {
                let view = views.index(i)
                guard view.get("id").is_string() else { continue }
                view_edits[view.get("id").as_string()] = @core.ViewHistoryEdit::{
                  from_ch: view.get("fromCh").as_int(),
                  to_ch: view.get("toCh").as_int(),
                  text: str_array_of(view.get("text")),
                }
              }
            }
            @core.HistChange::new(
              pos_of(c.get("from")),
              pos_of(c.get("to")),
              str_array_of(c.get("text")),
              full=c.get("full").truthy(),
              view_edits~,
            )
          }),
        ),
      )
    }
  })
}

///|
fn token_to(t : @core.Token) -> JsVal {
  let o = JsVal::object()
  o.set("start", js_int(t.start()))
  o.set("end", js_int(t.end()))
  o.set("string", js_str(t.string()))
  o.set("type", js_opt_str(t.type_()))
  o.set("state", state_to_js(t.state()))
  o
}

///|
extern "js" fn define_getter(o : JsVal, name : String, f : () -> JsVal) -> Unit = "(o, n, f) => Object.defineProperty(o, n, {get: f, set(v) { Object.defineProperty(this, n, {value: v, writable: true, configurable: true}) }, configurable: true})"

///|
fn display_to(cm : @core.Editor) -> JsVal {
  let d = cm.display()
  let o = JsVal::object()
  o.set("wrapper", d.wrapper().to_jsval())
  o.set("scroller", d.scroller().to_jsval())
  o.set("lineDiv", d.line_div().to_jsval())
  o.set("lineSpace", d.line_space().to_jsval())
  o.set("sizer", d.sizer().to_jsval())
  o.set("mover", d.mover().to_jsval())
  o.set("gutters", d.gutters().to_jsval())
  o.set("cursorDiv", d.cursor_div().to_jsval())
  o.set("selectionDiv", d.selection_div().to_jsval())
  o.set("measure", d.measure_node().to_jsval())
  o.set("lineMeasure", d.line_measure().to_jsval())
  define_getter(o, "viewFrom", () => js_int(cm.display().view_from()))
  define_getter(o, "viewTo", () => js_int(cm.display().view_to()))
  define_getter(o, "viewOffset", () => js_num(cm.display().view_offset()))
  define_getter(o, "barWidth", () => js_num(cm.display().bar_width()))
  define_getter(o, "barHeight", () => js_num(cm.display().bar_height()))
  define_getter(o, "nativeBarWidth", () => {
    js_num(cm.display().native_bar_width())
  })
  define_getter(o, "shift", () => js_bool(cm.display().shift()))
  define_getter(o, "maxLine", () => opt_line_to(cm.display().max_line()))
  define_getter(o, "cachedTextHeight", () => {
    match cm.display().cached_text_height() {
      Some(h) => js_num(h)
      None => JsVal::null()
    }
  })
  define_getter(o, "externalMeasured", () => {
    match cm.display().external_measured_line() {
      Some(l) => {
        let x = JsVal::object()
        x.set("line", line_to(l))
        x
      }
      None => JsVal::null()
    }
  })
  define_getter(o, "view", () => {
    js_array(
      cm
      .display()
      .view_lines()
      .map(v => {
        let x = JsVal::object()
        x.set("line", line_to(v.0))
        x.set(
          "node",
          match v.1 {
            Some(n) => n.to_jsval()
            None => JsVal::null()
          },
        )
        x.set("size", js_int(v.2))
        x.set(
          "text",
          match v.3 {
            Some(n) => n.to_jsval()
            None => JsVal::null()
          },
        )
        x
      }),
    )
  })
  let input = JsVal::object()
  input.set("getField", w0(() => cm.display().input().get_field().to_jsval()))
  input.set(
    "focus",
    w0(() => {
      cm.display().input().focus()
      unit()
    }),
  )
  input.set(
    "blur",
    w0(() => {
      cm.display().input().blur()
      unit()
    }),
  )
  input.set("poll", w0(() => js_bool(cm.display().input().poll())))
  input.set(
    "reset",
    w1(t => {
      cm.display().input().reset(t.truthy())
      unit()
    }),
  )
  input.set(
    "updateFromDOM",
    w0(() => {
      run_update_from_dom(cm)
      unit()
    }),
  )
  input.set(
    "ensurePolled",
    w0(() => {
      cm.display().input().ensure_polled()
      unit()
    }),
  )
  define_getter(input, "textarea", () => {
    cm.display().input().get_field().to_jsval()
  })
  define_getter(input, "div", () => cm.display().input().get_field().to_jsval())
  o.set("input", input)
  o
}

///|
fn key_binding_of(v : JsVal) -> @core.KeyBinding? {
  if v.is_nullish() {
    None
  } else if v.is_string() {
    let s = v.as_string()
    if s == "..." {
      Some(Multi)
    } else {
      Some(Cmd(s))
    }
  } else if v.is_bool() && !v.as_bool() {
    Some(Disabled)
  } else if v.is_function() {
    Some(
      Fn(cm => {
        let pos = match @core.current_binding_pos() {
          Some(p) => pos_to(p)
          None => JsVal::null()
        }
        if j("callBinding").call3(v, JsVal::wrap(cm), pos).truthy() {
          raise @core.Pass
        }
      }),
    )
  } else {
    None
  }
}

///|
/// A MoonBit keymap backed by a live JavaScript keymap object.
fn keymap_of_js(v : JsVal) -> @core.KeyMap {
  let cached = v.get("__mbmap")
  if !cached.is_nullish() {
    return cached.unsafe_cast()
  }
  let km = @core.KeyMap::new(Map([]), name?=opt_str_of(v.get("name")))
  km.set_call((key, _) => {
    key_binding_of(j("keyMapBinding").call2(v, js_str(key)))
  })
  km.set_dyn_fallthrough(() => {
    let f = j("keyMapFallthrough").call1(v)
    Array::makei(f.length(), i => {
      let x = f.index(i)
      if x.is_string() {
        @core.KeyMapRef::Named(x.as_string())
      } else {
        Inline(keymap_of_js(x))
      }
    })
  })
  if v.get("attach").is_function() {
    km.set_attach((cm, prev) => {
      ignore(
        v
        .get("attach")
        .call2(
          ed_to(cm),
          match prev {
            Some(p) => keymap_js_of(p)
            None => JsVal::null()
          },
        ),
      )
    })
  }
  if v.get("detach").is_function() {
    km.set_detach((cm, next) => {
      ignore(
        v
        .get("detach")
        .call2(
          ed_to(cm),
          match next {
            Some(p) => keymap_js_of(p)
            None => JsVal::null()
          },
        ),
      )
    })
  }
  JsVal::wrap(km).set_hidden("__js", v)
  v.set_hidden("__mbmap", JsVal::wrap(km))
  km
}

///|
fn keymap_js_of(km : @core.KeyMap) -> JsVal {
  let v = JsVal::wrap(km).get("__js")
  if v.is_nullish() {
    JsVal::null()
  } else {
    v
  }
}

///|
fn export_key_map(name : String) -> JsVal {
  let o = JsVal::object()
  match @core.get_key_map_by_name(name) {
    Some(km) => {
      for k, b in km.bindings() {
        match b {
          Cmd(c) => o.set(k, js_str(c))
          Disabled => o.set(k, js_bool(false))
          Multi => o.set(k, js_str("..."))
          Fn(_) => ()
        }
      }
      let ft = km.fallthrough()
      if ft.length() > 0 {
        o.set(
          "fallthrough",
          js_array(
            ft.map(r => {
              match r {
                Named(n) => js_str(n)
                Inline(_) => JsVal::null()
              }
            }),
          ),
        )
      }
    }
    None => ()
  }
  o
}

///|
let listeners_key : String = "__mbListeners"

///|
fn emitter_of(kind : String, mb : JsVal) -> @core.Emitter {
  match kind {
    "editor" => ed_of(mb).emitter()
    "doc" => doc_of(mb).emitter()
    "marker" => marker_of(mb).emitter()
    "widget" => widget_of(mb).emitter()
    _ => line_of(mb).emitter()
  }
}

///|
fn listen(kind : String, mb : JsVal, ty : String) -> Unit {
  let wrapper = mb.get("__js")
  let handler : @core.Handler = args => {
    ignore(
      j("dispatch").call3(wrapper, js_str(ty), js_array(args.map(ev_arg_to))),
    )
  }
  let store = match mb.get(listeners_key) {
    v if v.is_nullish() => {
      let o = JsVal::object()
      mb.set(listeners_key, o)
      o
    }
    v => v
  }
  store.set(ty, JsVal::wrap(handler))
  emitter_of(kind, mb).on(ty, handler)
}

///|
fn unlisten(kind : String, mb : JsVal, ty : String) -> Unit {
  let store = mb.get(listeners_key)
  if store.is_nullish() || store.get(ty).is_nullish() {
    return
  }
  let handler : @core.Handler = store.get(ty).unsafe_cast()
  emitter_of(kind, mb).off(ty, handler)
  store.delete(ty)
}

///|
fn run_update_from_dom(cm : @core.Editor) -> Unit {
  cm.operation(() => cm.display().input().update_from_dom())
}
