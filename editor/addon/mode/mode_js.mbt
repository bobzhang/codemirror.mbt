// Port of the JavaScript API of the mode addons (addon/mode/overlay.js,
// addon/mode/multiplex.js and addon/mode/simple.js), backed by the native
// implementations in the `mode` and `mode/simple` packages.

///|
using @js {type JsVal, type RegExp}

///|
extern "js" fn is_regexp(v : JsVal) -> Bool = "(v) => v instanceof RegExp"

///|
fn delim_of_js(v : JsVal) -> @cm_mode.Delim {
  if is_regexp(v) {
    Re(RegExp::from_jsval(v))
  } else {
    Lit(v.as_string())
  }
}

///|
fn opt_string(v : JsVal) -> String? {
  if v.is_nullish() {
    None
  } else {
    Some(v.as_string())
  }
}

///|
/// The JS match array for a match (groups, `index` and `input`).
fn match_to_js(m : @js.Match) -> JsVal {
  let arr = JsVal::array()
  for g in m.groups {
    arr.push(
      match g {
        Some(s) => JsVal::from_string(s)
        None => JsVal::undefined()
      },
    )
  }
  arr.set("index", JsVal::from_int(m.index))
  arr.set("input", JsVal::from_string(m.input))
  arr
}

///|
fn token_of_js(v : JsVal) -> @simple.Token {
  if v.is_nullish() {
    NoToken
  } else if v.is_function() {
    Func(m => {
      let r = v.call1(match_to_js(m))
      if r.is_nullish() {
        None
      } else {
        Some(r.as_string())
      }
    })
  } else if v.is_array() {
    let styles = []
    for i in 0..<v.length() {
      styles.push(opt_string(v.index(i)))
    }
    Styles(styles)
  } else {
    Style(v.as_string())
  }
}

///|
fn regexp_parts(v : JsVal) -> (String?, String) {
  if v.is_nullish() {
    (None, "")
  } else if is_regexp(v) {
    // Like the original's toRegex, only the i and u flags carry over.
    let r = RegExp::from_jsval(v)
    let f = r.flags()
    (
      Some(r.source()),
      (if @js.str_index_of(f, "i", 0) >= 0 { "i" } else { "" }) +
      (if @js.str_index_of(f, "u", 0) >= 0 { "u" } else { "" }),
    )
  } else {
    (Some(v.as_string()), "")
  }
}

///|
fn spec_of_js(v : JsVal) -> @cm_mode.ModeSpec {
  if v.is_string() {
    @cm_mode.ModeSpec::new(v.as_string())
  } else {
    @cm_mode.ModeSpec::from_json(@jsapi.rich_json_of(v))
  }
}

///|
fn rule_of_js(data : JsVal) -> @simple.Rule {
  let (regex, flags) = regexp_parts(data.get("regex"))
  let mode = data.get("mode")
  let (mode_end, mode_end_flags) = if mode.truthy() {
    regexp_parts(mode.get("end"))
  } else {
    (None, "")
  }
  @simple.rule(
    regex?,
    flags~,
    token=token_of_js(data.get("token")),
    sol=data.get("sol").truthy(),
    next?=opt_string(data.get("next")),
    push?=opt_string(data.get("push")),
    pop=data.get("pop").truthy(),
    indent=data.get("indent").truthy(),
    dedent=data.get("dedent").truthy(),
    dedent_if_line_start=!data
      .get("dedentIfLineStart")
      .strict_eq(JsVal::from_bool(false)),
    mode?=if mode.truthy() { Some(spec_of_js(mode.get("spec"))) } else { None },
    mode_end?,
    mode_end_flags~,
    persistent=mode.truthy() && mode.get("persistent").truthy(),
    force_end=!(mode.truthy() &&
      mode.get("forceEnd").strict_eq(JsVal::from_bool(false))),
  )
}

///|
extern "js" fn throw_error(msg : String) -> Unit = "(m) => { throw new Error(m) }"

///|
fn states_of_js(
  states : JsVal,
) -> (Array[(String, Array[@simple.Rule])], @simple.Meta) {
  if !states.has("start") {
    throw_error("Undefined state start in simple mode")
  }
  let list = []
  for name in states.keys() {
    let orig = states.get(name)
    let rules = []
    // (Like the original, `meta` itself is also taken as an empty state.)
    if orig.is_array() {
      for i in 0..<orig.length() {
        let r = orig.index(i)
        let next = if r.get("next").truthy() {
          r.get("next")
        } else {
          r.get("push")
        }
        if next.truthy() && !states.has(next.as_string()) {
          throw_error("Undefined state " + next.as_string() + " in simple mode")
        }
        rules.push(rule_of_js(r))
      }
    }
    list.push((name, rules))
  }
  let meta = states.get("meta")
  let props : Map[String, Json] = Map([])
  let known = [
    "dontIndentStates", "electricInput", "electricChars", "lineComment", "blockCommentStart",
    "blockCommentEnd", "blockCommentLead",
  ]
  if meta.truthy() {
    for k in meta.keys() {
      if !known.contains(k) {
        props[k] = @jsapi.rich_json_of(meta.get(k))
      }
    }
  }
  let get = (k : String) => {
    if meta.truthy() {
      meta.get(k)
    } else {
      JsVal::undefined()
    }
  }
  let dont = get("dontIndentStates")
  let dont_list = []
  if dont.truthy() {
    for i in 0..<dont.length() {
      dont_list.push(dont.index(i).as_string())
    }
  }
  let ei = get("electricInput")
  (
    list,
    @simple.Meta::new(
      dont_indent_states=dont_list,
      electric_input?=if is_regexp(ei) {
        Some(RegExp::from_jsval(ei))
      } else {
        None
      },
      electric_chars?=opt_string(get("electricChars")),
      line_comment?=opt_string(get("lineComment")),
      block_comment_start?=opt_string(get("blockCommentStart")),
      block_comment_end?=opt_string(get("blockCommentEnd")),
      block_comment_lead?=opt_string(get("blockCommentLead")),
      props~,
    ),
  )
}

///|
fn init {
  @jsapi.register_installer(cm => {
    cm.set(
      "overlayMode",
      @jsapi.js_function(args => {
        @jsapi.mode_to_js_value(
          @cm_mode.overlay_mode(
            @jsapi.mode_of_js_value(args.index(0)),
            @jsapi.mode_of_js_value(args.index(1)),
            combine=args.index(2).truthy(),
          ),
        )
      }),
    )
    cm.set(
      "multiplexingMode",
      @jsapi.js_function(args => {
        let others = []
        for i in 1..<args.length() {
          let o = args.index(i)
          others.push(
            @cm_mode.InnerMode::new(
              delim_of_js(o.get("open")),
              close?=if o.get("close").is_nullish() {
                None
              } else {
                Some(delim_of_js(o.get("close")))
              },
              @jsapi.mode_of_js_value(o.get("mode")),
              delim_style?=opt_string(o.get("delimStyle")),
              inner_style?=opt_string(o.get("innerStyle")),
              parse_delimiters=o.get("parseDelimiters").truthy(),
            ),
          )
        }
        @jsapi.mode_to_js_value(
          @cm_mode.multiplexing_mode(
            @jsapi.mode_of_js_value(args.index(0)),
            others,
          ),
        )
      }),
    )
    cm.set(
      "simpleMode",
      @jsapi.js_function(args => {
        let (states, meta) = states_of_js(args.index(1))
        @jsapi.mode_to_js_value(
          @simple.simple_mode(
            @jsapi.mode_config_of_js(args.index(0)),
            "",
            states,
            meta,
          ),
        )
      }),
    )
    cm.set(
      "defineSimpleMode",
      @jsapi.js_function(args => {
        let (states, meta) = states_of_js(args.index(1))
        @simple.define_simple_mode(args.index(0).as_string(), states, meta~)
        JsVal::undefined()
      }),
    )
  })
}
