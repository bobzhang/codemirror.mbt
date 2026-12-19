// Running a mode over text outside an editor (ports of
// addon/runmode/runmode.js and addon/runmode/colorize.js).

///|
using @js {type JsVal, type Node}

///|
/// Called for each token: its text, style, line number, start column and
/// the mode's state.
pub type TokenCallback = (String, String?, Int32, Int32, &@mode.ModeState) -> Unit

///|
/// Tokenize `text` with the mode `spec`, calling `callback` for each token
/// (and with "\n" between lines).
pub fn run_mode(
  text : String,
  spec : @mode.ModeSpec,
  callback : TokenCallback,
  config~ : @mode.ModeConfig = @mode.ModeConfig::new(),
  state? : &@mode.ModeState,
) -> Unit {
  let mode = @mode.get_mode(config, spec)
  let lines = @model.split_lines_auto(text)
  let state = match state {
    Some(s) => s
    None => @mode.start_state(mode)
  }
  for i in 0..<lines.length() {
    if i != 0 {
      callback("\n", None, i, 0, state)
    }
    // (The original's streams get no tab size, so they use 8.)
    let stream = @mode.StringStream::new(lines[i], oracle={ lines, i, })
    if stream.string == "" {
      ignore(@mode.blank_line_of(state, stream))
    }
    while !stream.eol() {
      let style = state.token(stream)
      callback(stream.current(), style, i, stream.start, state)
      stream.start = stream.pos
    }
  }
}

///|
priv struct Oracle {
  lines : Array[String]
  i : Int32
}

///|
impl @mode.LineOracle for Oracle with fn look_ahead(self, n) {
  self.lines.get(self.i + n)
}

///|
impl @mode.LineOracle for Oracle with fn base_token(_, _) {
  None
}

///|
let spaces_re : @js.RegExp = @js.RegExp::new(" +", flags="g")

///|
/// A callback that renders tokens into `node` (as `cm-` styled spans, with
/// tabs expanded).
pub fn dom_callback(node : Node, tab_size : Int32) -> TokenCallback {
  let doc = @js.document()
  node.set_text_content("")
  let mut col = 0
  (text, style, _, _, _) => {
    if text == "\n" {
      ignore(node.append_child(@js.create_text_node(doc, text)))
      col = 0
      return
    }
    let mut content = ""
    // replace tabs
    let mut pos = 0
    while true {
      let idx = @js.str_index_of(text, "\t", pos)
      if idx == -1 {
        content += @js.str_slice(text, pos, text.length())
        col += text.length() - pos
        break
      } else {
        col += idx - pos
        content += @js.str_slice(text, pos, idx)
        let size = tab_size - col % tab_size
        col += size
        for _ in 0..<size {
          content += " "
        }
        pos = idx + 1
      }
    }
    // Create a node with token style and append it to the callback DOM
    // element.
    match style {
      Some(s) if s != "" => {
        let sp = node.append_child(@js.create_element(doc, "span"))
        sp.set_class_name("cm-" + spaces_re.replace(s, " cm-"))
        ignore(sp.append_child(@js.create_text_node(doc, content)))
      }
      _ => ignore(node.append_child(@js.create_text_node(doc, content)))
    }
  }
}

///|
fn defaults() -> JsVal {
  @jsapi.js_codemirror().get("defaults")
}

///|
fn default_config() -> @mode.ModeConfig {
  let d = defaults()
  if d.is_nullish() {
    @mode.ModeConfig::new()
  } else {
    @mode.ModeConfig::new(
      indent_unit=d.get("indentUnit").as_int(),
      tab_size=d.get("tabSize").as_int(),
    )
  }
}

///|
fn spec_of_js(v : JsVal) -> @mode.ModeSpec {
  if v.is_string() {
    @mode.ModeSpec::new(v.as_string())
  } else {
    @mode.ModeSpec::from_json(@jsapi.rich_json_of(v))
  }
}

///|
let is_block_re : @js.RegExp = @js.RegExp::new(
  "^(p|li|div|h\\\\d|pre|blockquote|td)$",
)

///|
fn text_content(node : Node, out : Array[String]) -> Unit {
  if node.node_type() == 3 {
    out.push(node.node_value())
    return
  }
  let mut ch = node.first_child()
  while ch is Some(c) {
    text_content(c, out)
    // (The original tests the node type, so this never matches.)
    if is_block_re.matches(node.node_type().to_string()) {
      out.push("\n")
    }
    ch = c.next_sibling()
  }
}

///|
extern "js" fn pre_elements() -> JsVal = "() => document.body.getElementsByTagName('pre')"

///|
fn init {
  @jsapi.register_installer(cm => {
    cm.set(
      "runMode",
      @jsapi.js_function(args => {
        let text = args.index(0).as_string()
        let spec = spec_of_js(args.index(1))
        let callback = args.index(2)
        let options = args.index(3)
        let config = default_config()
        let tab_size = if !options.is_nullish() &&
          options.get("tabSize").truthy() {
          options.get("tabSize").as_int()
        } else {
          config.tab_size
        }
        let cb = if !callback.get("appendChild").is_nullish() {
          dom_callback(Node::from_jsval(callback), tab_size)
        } else {
          (text, style, line, start, _) => {
            // Line breaks get only the text, like the original's.
            if text == "\n" && style is None && start == 0 {
              ignore(callback.call1(JsVal::from_string(text)))
              return
            }
            ignore(
              callback.apply(
                @jsapi.js_array_of([
                  JsVal::from_string(text),
                  match style {
                    Some(s) => JsVal::from_string(s)
                    None => JsVal::null()
                  },
                  JsVal::from_int(line),
                  JsVal::from_int(start),
                ]),
              ),
            )
          }
        }
        run_mode(
          text,
          spec,
          cb,
          config=@mode.ModeConfig::new(
            indent_unit=config.indent_unit,
            tab_size~,
          ),
        )
        JsVal::undefined()
      }),
    )
    cm.set(
      "colorize",
      @jsapi.js_function(args => {
        let mut collection = args.index(0)
        if !collection.truthy() {
          collection = pre_elements()
        }
        let default_mode = args.index(1)
        for i in 0..<collection.length() {
          let node = Node::from_jsval(collection.index(i))
          let mode = match node.get_attribute("data-lang") {
            Some(m) if m != "" => JsVal::from_string(m)
            _ => default_mode
          }
          if !mode.truthy() {
            continue
          }
          let text = []
          text_content(node, text)
          node.set_text_content("")
          ignore(
            cm
            .get("runMode")
            .apply(
              @jsapi.js_array_of([
                JsVal::from_string(text.join("")),
                mode,
                node.to_jsval(),
              ]),
            ),
          )
          node.set_class_name(node.class_name() + " cm-s-default")
        }
        JsVal::undefined()
      }),
    )
  })
}
