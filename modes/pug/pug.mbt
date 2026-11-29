// Pug (formerly Jade) mode (port of mode/pug/pug.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
/// Stands for the original's `true` token result ("consumed, no style").
let truthy : String = "\u{0}true"

///|
/// The original's "infinite" indentation.
let infinity : Int32 = 1000000000

///|
fn attrs_nest(c : String?) -> String? {
  match c {
    Some("{") => Some("}")
    Some("(") => Some(")")
    Some("[") => Some("]")
    _ => None
  }
}

///|
priv struct PugState {
  js_mode : @mode.Mode
  config : @mode.ModeConfig
  mut java_script_line : Bool
  mut java_script_line_excludes_colon : Bool
  mut java_script_arguments : Bool
  mut java_script_arguments_depth : Int32
  mut is_interpolating : Bool
  mut interpolation_nesting : Int32
  mut js_state : &@mode.ModeState
  mut rest_of_line : String
  mut is_include_filtered : Bool
  mut is_each : Bool
  mut last_tag : String
  mut script_type : String
  mut is_attrs : Bool
  mut attrs_nest : Array[String]
  mut in_attribute_name : Bool
  mut attribute_is_type : Bool
  mut attr_value : String
  mut indent_of : Int32
  mut inner_offset : Int32
  mut indent_token : String?
  mut inner_mode : @mode.Mode?
  mut inner_state : &@mode.ModeState?
  mut inner_mode_for_line : Bool
  /// Not part of the original's State (so not copied).
  mut mixin_call_after : Bool
}

///|
fn js_token(stream : @mode.StringStream, state : PugState) -> String? {
  state.js_state.token(stream)
}

///|
fn or_true(s : String?) -> String? {
  match s {
    Some(x) if x != "" => Some(x)
    _ => Some(truthy)
  }
}

///|
fn java_script(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.sol() {
    // if javaScriptLine was set at end of line, ignore it
    state.java_script_line = false
    state.java_script_line_excludes_colon = false
  }
  if state.java_script_line {
    if state.java_script_line_excludes_colon && stream.peek() == Some(":") {
      state.java_script_line = false
      state.java_script_line_excludes_colon = false
      return None
    }
    let tok = js_token(stream, state)
    if stream.eol() {
      state.java_script_line = false
    }
    return or_true(tok)
  }
  None
}

///|
fn java_script_arguments(
  stream : @mode.StringStream,
  state : PugState,
) -> String? {
  if state.java_script_arguments {
    if state.java_script_arguments_depth == 0 && stream.peek() != Some("(") {
      state.java_script_arguments = false
      return None
    }
    if stream.peek() == Some("(") {
      state.java_script_arguments_depth += 1
    } else if stream.peek() == Some(")") {
      state.java_script_arguments_depth -= 1
    }
    if state.java_script_arguments_depth == 0 {
      state.java_script_arguments = false
      return None
    }
    return or_true(js_token(stream, state))
  }
  None
}

///|
fn match_kw(stream : @mode.StringStream, r : RegExp) -> String? {
  if stream.matches(r) {
    Some("keyword")
  } else {
    None
  }
}

///|
let yield_re : RegExp = re("^yield\\b")

///|
let doctype_re : RegExp = re("^(?:doctype) *([^\\n]+)?")

///|
fn interpolation(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.match_str("#{") {
    state.is_interpolating = true
    state.interpolation_nesting = 0
    return Some("punctuation")
  }
  None
}

///|
fn interpolation_continued(
  stream : @mode.StringStream,
  state : PugState,
) -> String? {
  if state.is_interpolating {
    if stream.peek() == Some("}") {
      state.interpolation_nesting -= 1
      if state.interpolation_nesting < 0 {
        ignore(stream.next())
        state.is_interpolating = false
        return Some("punctuation")
      }
    } else if stream.peek() == Some("{") {
      state.interpolation_nesting += 1
    }
    return or_true(js_token(stream, state))
  }
  None
}

///|
let case_re : RegExp = re("^case\\b")

///|
let when_re : RegExp = re("^when\\b")

///|
let default_re : RegExp = re("^default\\b")

///|
let extends_re : RegExp = re("^extends?\\b")

///|
let append_re : RegExp = re("^append\\b")

///|
let prepend_re : RegExp = re("^prepend\\b")

///|
let block_re : RegExp = re("^block\\b *(?:(prepend|append)\\b)?")

///|
let include_re : RegExp = re("^include\\b")

///|
let include_filtered_re : RegExp = re("^include:([a-zA-Z0-9\\-]+)")

///|
let mixin_re : RegExp = re("^mixin\\b")

///|
let call_re : RegExp = re("^\\+([-\\w]+)")

///|
let named_args_re : RegExp = re("^\\( *[-\\w]+ *=")

///|
let conditional_re : RegExp = re("^(if|unless|else if|else)\\b")

///|
let each_re : RegExp = re("^(- *)?(each|for)\\b")

///|
let in_re : RegExp = re("^ in\\b")

///|
let while_re : RegExp = re("^while\\b")

///|
let tag_re : RegExp = re("^(\\w(?:[-:\\w]*\\w)?)\\/?")

///|
let filter_re : RegExp = re("^:([\\w\\-]+)")

///|
let code_re : RegExp = re("^(!?=|-)")

///|
let id_re : RegExp = re("^#([\\w-]+)")

///|
let class_re : RegExp = re("^\\.([\\w-]+)")

///|
let attr_name_re : RegExp = re("^[^=,\\)!]+")

///|
let attributes_re : RegExp = re("^&attributes\\b")

///|
let comment_re : RegExp = re("^ *\\/\\/(-)?([^\\n]*)")

///|
let colon_re : RegExp = re("^: *")

///|
let text_re : RegExp = re("^(?:\\| ?| )([^\\n]+)")

///|
let html_re : RegExp = re("^(<[^\\n]*)")

///|
let trailing_comma_re : RegExp = re(",\\s*$")

///|
let bang_re : RegExp = re("^!")

///|
let quotes_re : RegExp = RegExp::new("\"|'", flags="g")

///|
fn set_rest(state : PugState, r : String) -> String? {
  state.rest_of_line = r
  Some("keyword")
}

///|
fn include_filtered_continued(
  stream : @mode.StringStream,
  state : PugState,
) -> String? {
  if state.is_include_filtered {
    let tok = filter(stream, state)
    state.is_include_filtered = false
    state.rest_of_line = "string"
    return tok
  }
  None
}

///|
fn call(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.matches(call_re) {
    if !stream.matches(named_args_re, consume=false) {
      state.java_script_arguments = true
      state.java_script_arguments_depth = 0
    }
    return Some("variable")
  }
  if stream.match_str("+#{", consume=false) {
    ignore(stream.next())
    state.mixin_call_after = true
    return interpolation(stream, state)
  }
  None
}

///|
fn call_arguments(stream : @mode.StringStream, state : PugState) -> String? {
  if state.mixin_call_after {
    state.mixin_call_after = false
    if !stream.matches(named_args_re, consume=false) {
      state.java_script_arguments = true
      state.java_script_arguments_depth = 0
    }
    return Some(truthy)
  }
  None
}

///|
fn each_continued(stream : @mode.StringStream, state : PugState) -> String? {
  if state.is_each {
    if stream.matches(in_re) {
      state.java_script_line = true
      state.is_each = false
      return Some("keyword")
    } else if stream.sol() || stream.eol() {
      state.is_each = false
    } else if stream.next() is Some(_) {
      while !stream.matches(in_re, consume=false) && stream.next() is Some(_) {

      }
      return Some("variable")
    }
  }
  None
}

///|
fn tag(stream : @mode.StringStream, state : PugState) -> String? {
  match stream.match_re(tag_re) {
    Some(m) => {
      state.last_tag = @js.to_lower(m.group(1).unwrap_or(""))
      if state.last_tag == "script" {
        state.script_type = "application/javascript"
      }
      Some("tag")
    }
    None => None
  }
}

///|
fn filter(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.matches(filter_re) {
    let cur = stream.current()
    set_inner_mode(stream, state, Some(@js.str_slice(cur, 1, cur.length())))
    return Some("atom")
  }
  None
}

///|
fn attrs(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.peek() == Some("(") {
    ignore(stream.next())
    state.is_attrs = true
    state.attrs_nest = []
    state.in_attribute_name = true
    state.attr_value = ""
    state.attribute_is_type = false
    return Some("punctuation")
  }
  None
}

///|
extern "js" fn is_var_decl(src : String) -> Bool =
  #|(s) => { try { Function('', 'var x ' + s); return true } catch (e) { return false } }

///|
fn attrs_continued(stream : @mode.StringStream, state : PugState) -> String? {
  if state.is_attrs {
    match attrs_nest(stream.peek()) {
      Some(n) => state.attrs_nest.push(n)
      None => ()
    }
    if state.attrs_nest.last() is Some(l) && stream.peek() == Some(l) {
      ignore(state.attrs_nest.pop())
    } else if stream.eat(")") is Some(_) {
      state.is_attrs = false
      return Some("punctuation")
    }
    if state.in_attribute_name && stream.matches(attr_name_re) {
      if stream.peek() == Some("=") || stream.peek() == Some("!") {
        state.in_attribute_name = false
        state.js_state = @mode.start_state(state.js_mode)
        state.attribute_is_type = state.last_tag == "script" &&
          @js.to_lower(@js.str_trim(stream.current())) == "type"
      }
      return Some("attribute")
    }
    let tok = js_token(stream, state)
    if state.attribute_is_type && tok == Some("string") {
      state.script_type = stream.current()
    }
    if state.attrs_nest.length() == 0 &&
      (
        tok == Some("string") ||
        tok == Some("variable") ||
        tok == Some("keyword")
      ) {
      let src = bang_re.replace(
        trailing_comma_re.replace(state.attr_value, ""),
        "",
      )
      if is_var_decl(src) {
        state.in_attribute_name = true
        state.attr_value = ""
        stream.back_up(stream.current().length())
        return attrs_continued(stream, state)
      }
      // not the end of an attribute
    }
    state.attr_value += stream.current()
    return or_true(tok)
  }
  None
}

///|
fn attributes_block(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.matches(attributes_re) {
    state.java_script_arguments = true
    state.java_script_arguments_depth = 0
    return Some("keyword")
  }
  None
}

///|
fn comment(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.matches(comment_re) {
    state.indent_of = stream.indentation()
    state.indent_token = Some("comment")
    return Some("comment")
  }
  None
}

///|
fn text(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.matches(text_re) {
    return Some("string")
  }
  if stream.matches(html_re, consume=false) {
    // html string
    set_inner_mode(stream, state, Some("htmlmixed"))
    state.inner_mode_for_line = true
    return inner_mode(stream, state, true)
  }
  None
}

///|
fn dot(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.eat(".") is Some(_) {
    let mut inner = None
    let script_type = @js.to_lower(state.script_type)
    if state.last_tag == "script" &&
      @js.str_index_of(script_type, "javascript", 0) != -1 {
      inner = Some(quotes_re.replace(script_type, ""))
    } else if state.last_tag == "style" {
      inner = Some("css")
    }
    set_inner_mode(stream, state, inner)
    return Some("dot")
  }
  None
}

///|
fn set_inner_mode(
  stream : @mode.StringStream,
  state : PugState,
  mode : String?,
) -> Unit {
  // (The original also consults a `config.innerModes` function, which mode
  // configurations here cannot carry.)
  let mode = match mode {
    Some(m) => @mode.get_mode(state.config, @mode.ModeSpec::new(m))
    None => @mode.null_mode()
  }
  state.indent_of = stream.indentation()
  if mode.name != "null" {
    state.inner_mode = Some(mode)
  } else {
    state.indent_token = Some("string")
  }
}

///|
fn inner_mode(
  stream : @mode.StringStream,
  state : PugState,
  force : Bool,
) -> String? {
  let indentation = stream.indentation()
  if indentation > state.indent_of ||
    (state.inner_mode_for_line && !stream.sol()) ||
    force {
    match state.inner_mode {
      Some(m) => {
        let inner_state = match state.inner_state {
          Some(s) => s
          None => {
            let s = @mode.start_state(m, base=indentation)
            state.inner_state = Some(s)
            s
          }
        }
        if stream.pos == 0 || stream.sol() || force {
          // Pug measures block indentation in columns. The child stream hides
          // UTF-16 units, and its start must stay within the leading whitespace.
          let columns = (state.indent_of + 2).min(indentation).max(0)
          let start = stream.line_start
          let prefix = stream.string
            .clamped_view(end=start + columns)
            .to_owned()
          let base = @mode.count_column(prefix, end=start, stream.tab_size)
          state.inner_offset = @mode.find_column(
              prefix,
              base + columns,
              stream.tab_size,
            ) -
            start
        }
        return stream.hide_first_chars(state.inner_offset, () => {
          or_true(inner_state.token(stream))
        })
      }
      None => {
        stream.skip_to_end()
        return match state.indent_token {
          Some(t) if t != "" => Some(t)
          _ => None
        }
      }
    }
  } else if stream.sol() {
    state.indent_of = infinity
    state.indent_token = None
    state.inner_mode = None
    state.inner_state = None
  }
  None
}

///|
fn rest_of_line(stream : @mode.StringStream, state : PugState) -> String? {
  if stream.sol() {
    // if restOfLine was set at end of line, ignore it
    state.rest_of_line = ""
  }
  if state.rest_of_line != "" {
    stream.skip_to_end()
    let tok = state.rest_of_line
    state.rest_of_line = ""
    return Some(tok)
  }
  None
}

///|
let steps : Array[(@mode.StringStream, PugState) -> String?] = [
  (s, st) => inner_mode(s, st, false),
  rest_of_line,
  interpolation_continued,
  include_filtered_continued,
  each_continued,
  attrs_continued,
  java_script,
  java_script_arguments,
  call_arguments,
  (s, _) => match_kw(s, yield_re),
  (s, _) => if s.matches(doctype_re) { Some("meta") } else { None },
  interpolation,
  (s, st) => {
    if s.matches(case_re) {
      st.java_script_line = true
      return Some("keyword")
    }
    None
  },
  (s, st) => {
    if s.matches(when_re) {
      st.java_script_line = true
      st.java_script_line_excludes_colon = true
      return Some("keyword")
    }
    None
  },
  (s, _) => match_kw(s, default_re),
  (s, st) => if s.matches(extends_re) { set_rest(st, "string") } else { None },
  (s, st) => if s.matches(append_re) { set_rest(st, "variable") } else { None },
  (s, st) => if s.matches(prepend_re) { set_rest(st, "variable") } else { None },
  (s, st) => if s.matches(block_re) { set_rest(st, "variable") } else { None },
  (s, st) => if s.matches(include_re) { set_rest(st, "string") } else { None },
  (s, st) => {
    if s.matches(include_filtered_re, consume=false) && s.match_str("include") {
      st.is_include_filtered = true
      return Some("keyword")
    }
    None
  },
  (s, st) => {
    if s.matches(mixin_re) {
      st.java_script_line = true
      return Some("keyword")
    }
    None
  },
  call,
  (s, st) => {
    if s.matches(conditional_re) {
      st.java_script_line = true
      return Some("keyword")
    }
    None
  },
  (s, st) => {
    if s.matches(each_re) {
      st.is_each = true
      return Some("keyword")
    }
    None
  },
  (s, st) => {
    if s.matches(while_re) {
      st.java_script_line = true
      return Some("keyword")
    }
    None
  },
  tag,
  filter,
  (s, st) => {
    if s.matches(code_re) {
      st.java_script_line = true
      return Some("punctuation")
    }
    None
  },
  (s, _) => if s.matches(id_re) { Some("builtin") } else { None },
  (s, _) => if s.matches(class_re) { Some("qualifier") } else { None },
  attrs,
  attributes_block,
  (s, _) => if s.sol() && s.eat_space() { Some("indent") } else { None },
  text,
  comment,
  (s, _) => if s.matches(colon_re) { Some("colon") } else { None },
  dot,
]

///|
impl @mode.ModeState for PugState with fn copy(self) {
  {
    ..self,
    js_state: @mode.copy_state(self.js_state),
    inner_state: match (self.inner_mode, self.inner_state) {
      (Some(_), Some(s)) => Some(@mode.copy_state(s))
      _ => None
    },
    attrs_nest: self.attrs_nest.copy(),
    mixin_call_after: false,
  }
}

///|
impl @mode.ModeState for PugState with fn token(self, stream) {
  for step in steps {
    match step(stream, self) {
      Some(t) if t != "" => return if t == truthy { None } else { Some(t) }
      _ => ()
    }
  }
  // fail
  ignore(stream.next())
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pug", (config, _) => {
    let js_mode = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
    @mode.Mode::new("pug", _ => {
      let st : PugState = {
        js_mode,
        config,
        java_script_line: false,
        java_script_line_excludes_colon: false,
        java_script_arguments: false,
        java_script_arguments_depth: 0,
        is_interpolating: false,
        interpolation_nesting: 0,
        js_state: @mode.start_state(js_mode),
        rest_of_line: "",
        is_include_filtered: false,
        is_each: false,
        last_tag: "",
        script_type: "",
        is_attrs: false,
        attrs_nest: [],
        in_attribute_name: true,
        attribute_is_type: false,
        attr_value: "",
        indent_of: infinity,
        inner_offset: 0,
        indent_token: Some(""),
        inner_mode: None,
        inner_state: None,
        inner_mode_for_line: false,
        mixin_call_after: false,
      }
      st
    })
  })
  @mode.define_mime("text/x-pug", @mode.ModeSpec::new("pug"))
  @mode.define_mime("text/x-jade", @mode.ModeSpec::new("pug"))
}

///|
fn init {
  register()
}
