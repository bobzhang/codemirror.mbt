// JSX mode (port of mode/jsx/jsx.js): JavaScript with embedded XML.

///|
using @js {type RegExp}

///|
/// A nesting level. `depth` is the number of open braces in a JS context;
/// in an XML context 0 means not in a tag, 1 in a tag, and 2 in a tag and a
/// JS block comment. The outermost JS context has no depth.
priv struct Ctx {
  state : &@mode.ModeState
  is_xml : Bool
  mut depth : Int32?
  prev : Ctx?
}

///|
fn copy_context(c : Ctx) -> Ctx {
  {
    state: c.state.copy(),
    is_xml: c.is_xml,
    depth: c.depth,
    prev: c.prev.map(copy_context),
  }
}

///|
priv struct Conf {
  indent_unit : Int32
  xml_mode : @mode.Mode
  js_mode : @mode.Mode
}

///|
priv struct JsxState {
  conf : Conf
  mut context : Ctx
}

///|
fn Conf::mode_of(self : Conf, c : Ctx) -> @mode.Mode {
  if c.is_xml {
    self.xml_mode
  } else {
    self.js_mode
  }
}

///|
fn flat_xml_indent(conf : Conf, state : &@mode.ModeState) -> Int32 {
  let tag_name = state.get("tagName")
  state.set("tagName", Json::null())
  let result = state.indent("", "")
  state.set("tagName", tag_name)
  ignore(conf)
  result.unwrap_or(0)
}

///|
fn call_func(
  mode : @mode.Mode,
  name : String,
  state : &@mode.ModeState,
) -> Unit {
  match mode.funcs.get(name) {
    Some(f) => ignore(f(state))
    None => ()
  }
}

///|
let comment_end_re : RegExp = RegExp::new("^.*?\\*\\/")

///|
let tag_rest_re : RegExp = RegExp::new("^[^>]*>\\s*$")

///|
let tag_word_re : RegExp = RegExp::new("\\btag\\b")

///|
let ends_gt_re : RegExp = RegExp::new(">$")

///|
let starts_lt_re : RegExp = RegExp::new("^<")

///|
let generic_re : RegExp = RegExp::new("^<([^<>]|<[^>]*>)+,\\s*>")

///|
fn token(stream : @mode.StringStream, state : JsxState) -> String? {
  if state.context.is_xml {
    xml_token(stream, state, state.context)
  } else {
    js_token(stream, state, state.context)
  }
}

///|
fn json_field(j : Json, key : String) -> Json {
  match j {
    Object(o) => o.get(key).unwrap_or(Json::null())
    _ => Json::null()
  }
}

///|
fn xml_token(
  stream : @mode.StringStream,
  state : JsxState,
  cx : Ctx,
) -> String? {
  let conf = state.conf
  if cx.depth == Some(2) {
    // Inside a JS /* */ comment
    if stream.matches(comment_end_re) {
      cx.depth = Some(1)
    } else {
      stream.skip_to_end()
    }
    return Some("comment")
  }
  if stream.peek() == Some("{") {
    call_func(conf.xml_mode, "skipAttribute", cx.state)
    let mut indent = flat_xml_indent(conf, cx.state)
    let mut xml_context = cx.state.get("context")
    // If JS starts on same line as tag
    if !(xml_context is Null) && stream.matches(tag_rest_re, consume=false) {
      while !(json_field(xml_context, "prev") is Null) &&
            !(json_field(xml_context, "startOfLine") is True) {
        xml_context = json_field(xml_context, "prev")
      }
      if json_field(xml_context, "startOfLine") is True {
        // If tag starts the line, use XML indentation level
        indent -= conf.indent_unit
      } else {
        // Else use JS indentation level
        match cx.prev {
          Some(p) =>
            match json_field(p.state.get("lexical"), "indented") {
              Number(n, ..) => indent = n.to_int()
              _ => ()
            }
          None => ()
        }
      }
    } else if cx.depth == Some(1) {
      // Else if inside of tag
      indent += conf.indent_unit
    }
    state.context = {
      state: @mode.start_state(conf.js_mode, base=indent),
      is_xml: false,
      depth: Some(0),
      prev: Some(state.context),
    }
    return None
  }
  if cx.depth == Some(1) {
    // Inside of tag
    if stream.peek() == Some("<") {
      // Tag inside of tag
      call_func(conf.xml_mode, "skipAttribute", cx.state)
      state.context = {
        state: @mode.start_state(
          conf.xml_mode,
          base=flat_xml_indent(conf, cx.state),
        ),
        is_xml: true,
        depth: Some(0),
        prev: Some(state.context),
      }
      return None
    } else if stream.match_str("//") {
      stream.skip_to_end()
      return Some("comment")
    } else if stream.match_str("/*") {
      cx.depth = Some(2)
      return token(stream, state)
    }
  }
  let style = cx.state.token(stream)
  let cur = stream.current()
  match style {
    Some(s) if tag_word_re.matches(s) =>
      if ends_gt_re.matches(cur) {
        if !(cx.state.get("context") is Null) {
          cx.depth = Some(0)
        } else {
          state.context = state.context.prev.unwrap_or(state.context)
        }
      } else if starts_lt_re.matches(cur) {
        cx.depth = Some(1)
      }
    Some(s) if s != "" => ()
    _ => {
      let stop = @js.str_index_of(cur, "{", 0)
      if stop > -1 {
        stream.back_up(cur.length() - stop)
      }
    }
  }
  style
}

///|
fn js_token(stream : @mode.StringStream, state : JsxState, cx : Ctx) -> String? {
  let conf = state.conf
  if stream.peek() == Some("<") &&
    !stream.matches(generic_re, consume=false) &&
    (match conf.js_mode.stream_funcs.get("expressionAllowed") {
      Some(f) => f(stream, cx.state) is True
      None => false
    }) {
    state.context = {
      state: @mode.start_state(
        conf.xml_mode,
        base=cx.state.indent("", "").unwrap_or(0),
      ),
      is_xml: true,
      depth: Some(0),
      prev: Some(state.context),
    }
    call_func(conf.js_mode, "skipExpression", cx.state)
    return None
  }
  let style = cx.state.token(stream)
  if (style is None || style == Some("")) && cx.depth is Some(depth) {
    let cur = stream.current()
    if cur == "{" {
      cx.depth = Some(depth + 1)
    } else if cur == "}" {
      cx.depth = Some(depth - 1)
      if depth - 1 == 0 {
        state.context = state.context.prev.unwrap_or(state.context)
      }
    }
  }
  style
}

///|
impl @mode.ModeState for JsxState with fn copy(self) {
  { conf: self.conf, context: copy_context(self.context), }
}

///|
impl @mode.ModeState for JsxState with fn token(self, stream) {
  token(stream, self)
}

///|
impl @mode.ModeState for JsxState with fn indent(self, text_after, line) {
  self.context.state.indent(text_after, line)
}

///|
impl @mode.ModeState for JsxState with fn inner_mode(self) {
  Some((self.conf.mode_of(self.context), self.context.state))
}

///|
pub fn jsx_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let xml_mode = @mode.get_mode(config, {
    name: "xml",
    options: {
      "allowMissing": Json::boolean(true),
      "multilineTagIndentPastTag": Json::boolean(false),
      "allowMissingTagName": Json::boolean(true),
    },
  })
  let js_mode = @mode.get_mode(
    config,
    match spec.get("base") {
      Some(Null) | None => @mode.ModeSpec::new("javascript")
      Some(b) => @mode.ModeSpec::from_json(b)
    },
  )
  let conf : Conf = { indent_unit: config.indent_unit, xml_mode, js_mode, }
  @mode.Mode::new(
    "jsx",
    _ => {
      let st : JsxState = {
        conf,
        context: {
          state: @mode.start_state(js_mode),
          is_xml: false,
          depth: None,
          prev: None,
        },
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("jsx", jsx_mode)
  @mode.define_mime("text/jsx", @mode.ModeSpec::new("jsx"))
  @mode.define_mime("text/typescript-jsx", {
    name: "jsx",
    options: { "base": { "name": "javascript", "typescript": true } },
  })
}

///|
fn init {
  register()
}
