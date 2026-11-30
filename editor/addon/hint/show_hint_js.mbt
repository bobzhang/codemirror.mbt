// Hint helpers and the JavaScript API of show-hint (`cm.showHint`,
// `cm.closeHint`, `CodeMirror.showHint`, `CodeMirror.hint.auto`,
// `CodeMirror.hint.fromList`).

///|
extern "js" fn set_flag(f : JsVal, key : String) -> Unit = "(f, k) => { f[k] = true }"

///|
fn applicable_helpers(cm : Editor, helpers : Array[JsVal]) -> Array[JsVal] {
  if !cm.something_selected() {
    helpers
  } else {
    helpers.filter(h => h.get("supportsSelection").truthy())
  }
}

///|
/// The `hint.auto` resolution: the mode's hint helpers, then its
/// `hintWords`, then `anyword`.
fn resolve_auto_hints(cm : Editor, pos : Pos) -> JsVal {
  let helpers = cm.get_helpers(pos, "hint")
  if helpers.length() > 0 {
    let resolved = @jsapi.js_function(args => {
      let cm = @jsapi.editor_of_js(args.index(0))
      let callback = args.index(1)
      let options = args.index(2)
      let app = applicable_helpers(cm, helpers)
      let run = Ref::Ref(fn(_i : Int32) {  })
      run.val = i => {
        if i == app.length() {
          ignore(callback.call1(JsVal::null()))
          return
        }
        fetch_hints(app[i], cm, options, result => {
          if result.truthy() && list_length(result) > 0 {
            ignore(callback.call1(result))
          } else {
            (run.val)(i + 1)
          }
        })
      }
      (run.val)(0)
      JsVal::undefined()
    })
    set_flag(resolved, "async")
    set_flag(resolved, "supportsSelection")
    resolved
  } else {
    match cm.get_helper(cm.get_cursor(), "hintWords") {
      Some(words) if words.truthy() =>
        @jsapi.js_function(args => {
          let o = JsVal::object()
          o.set("words", words)
          from_list(@jsapi.editor_of_js(args.index(0)), o)
        })
      _ =>
        @jsapi.js_function(args => {
          anyword_hint(@jsapi.editor_of_js(args.index(0)), args.index(1))
        })
    }
  }
}

///|
let word_char_re : RegExp = RegExp::new("\\w")

///|
/// Complete from `options.words`.
pub fn from_list(cm : Editor, options : JsVal) -> JsVal {
  let cur = cm.get_cursor()
  let token = cm.get_token_at(cur)
  let mut from = Pos::new(cur.line, token.start)
  let to = cur
  let term = if token.start < cur.ch &&
    word_char_re.matches(
      @js.str_char_at(token.string, cur.ch - token.start - 1),
    ) {
    @js.str_slice(token.string, 0, cur.ch - token.start)
  } else {
    from = cur
    ""
  }
  let found = []
  let words = options.get("words")
  for i in 0..<words.length() {
    let word = words.index(i)
    if @js.str_slice(word.as_string(), 0, term.length()) == term {
      found.push(word)
    }
  }
  if found.length() > 0 {
    let o = JsVal::object()
    o.set("list", @jsapi.js_array_of(found))
    o.set("from", pos_js(from))
    o.set("to", pos_js(to))
    o
  } else {
    JsVal::undefined()
  }
}

///|
/// Register a native hint function as `CodeMirror.hint.<name>`.
fn register_hint(name : String, f : (Editor, JsVal) -> JsVal) -> Unit {
  @jsapi.register_js_helper(
    "hint",
    name,
    @jsapi.js_function(args => {
      f(@jsapi.editor_of_js(args.index(0)), args.index(1))
    }),
  )
}

///|
fn init {
  @core.define_option("hintOptions", Json::null())
  @core.define_command("autocomplete", cm => show_hint(cm, JsVal::undefined()))
  let auto = JsVal::object()
  auto.set(
    "resolve",
    @jsapi.js_function(args => {
      resolve_auto_hints(
        @jsapi.editor_of_js(args.index(0)),
        @jsapi.pos_of_js(args.index(1)),
      )
    }),
  )
  @jsapi.register_js_helper("hint", "auto", auto)
  register_hint("fromList", from_list)
  @jsapi.define_extension("showHint", (cm, args) => {
    show_hint(@jsapi.editor_of_js(cm), args.index(0))
    JsVal::undefined()
  })
  @jsapi.define_extension("closeHint", (cm, _) => {
    close_hint(@jsapi.editor_of_js(cm))
    JsVal::undefined()
  })
  // This is the old interface, kept around for now to stay
  // backwards-compatible.
  @jsapi.register_installer(cmjs => {
    cmjs.set(
      "showHint",
      @jsapi.js_function(args => {
        let cm = args.index(0)
        let get_hints = args.index(1)
        let options = args.index(2)
        if !get_hints.truthy() {
          return call_method1(cm.get("showHint"), cm, options)
        }
        if options.truthy() && options.get("async").truthy() {
          set_flag(get_hints, "async")
        }
        let new_opts = JsVal::object()
        new_opts.set("hint", get_hints)
        if options.truthy() {
          for k in options.keys() {
            new_opts.set(k, options.get(k))
          }
        }
        call_method1(cm.get("showHint"), cm, new_opts)
      }),
    )
  })
}
