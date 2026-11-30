// Shared Pug token rules, in CodeMirror callback order.

///|
/// Stands for the original's `true` token result ("consumed, no style").
let truthy : String = "\u{0}true"

///|
/// The original's "infinite" indentation.
let infinity : Int32 = 1000000000

///|
fn attrs_nest(c : UInt16?) -> UInt16? {
  match c {
    Some('{') => Some('}')
    Some('(') => Some(')')
    Some('[') => Some(']')
    _ => None
  }
}

///|
/// Pug scanner with host-provided JavaScript and filter states.
pub struct PugState[T] {
  priv fresh_js : () -> T
  priv resolve : (String) -> ((Int32) -> T)?
  priv steps : Array[(Stream[T], PugState[T]) -> String?]
  priv mut java_script_line : Bool
  priv mut java_script_line_excludes_colon : Bool
  priv mut java_script_arguments : Bool
  priv mut java_script_arguments_depth : Int32
  priv mut is_interpolating : Bool
  priv mut interpolation_nesting : Int32
  priv mut js_state : T
  priv mut rest_of_line : String
  priv mut is_each : Bool
  priv mut last_tag : String
  priv mut script_type : String
  priv mut is_attrs : Bool
  priv mut attrs_nest : Array[UInt16]
  priv mut in_attribute_name : Bool
  priv mut attribute_is_type : Bool
  priv mut boundary : @javascript.ExpressionBoundary
  priv mut indent_of : Int32
  priv mut indent_token : String?
  priv mut inner_mode : ((Int32) -> T)?
  priv mut inner_state : T?
  priv mut inner_mode_for_line : Bool
  /// Not part of the original's State (so not copied).
  priv mut mixin_call_after : Bool
}

///|
fn[T] js_token(stream : Stream[T], state : PugState[T]) -> String? {
  (stream.child)(state.js_state, stream, None)
}

///|
fn or_true(s : String?) -> String? {
  match s {
    Some(x) if x != "" => Some(x)
    _ => Some(truthy)
  }
}

///|
fn[T] java_script(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.sol() {
    // if javaScriptLine was set at end of line, ignore it
    state.java_script_line = false
    state.java_script_line_excludes_colon = false
  }
  if state.java_script_line {
    if state.java_script_line_excludes_colon && stream.peek() == Some(':') {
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
fn[T] java_script_arguments(stream : Stream[T], state : PugState[T]) -> String? {
  if state.java_script_arguments {
    if state.java_script_arguments_depth == 0 && stream.peek() != Some('(') {
      state.java_script_arguments = false
      return None
    }
    if stream.peek() == Some('(') {
      state.java_script_arguments_depth += 1
    } else if stream.peek() == Some(')') {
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
fn[T] interpolation(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.match_str("#{") {
    state.is_interpolating = true
    state.interpolation_nesting = 0
    return Some("punctuation")
  }
  None
}

///|
fn[T] interpolation_continued(
  stream : Stream[T],
  state : PugState[T],
) -> String? {
  if state.is_interpolating {
    if stream.peek() == Some('}') {
      state.interpolation_nesting -= 1
      if state.interpolation_nesting < 0 {
        ignore(stream.advance())
        state.is_interpolating = false
        return Some("punctuation")
      }
    } else if stream.peek() == Some('{') {
      state.interpolation_nesting += 1
    }
    return or_true(js_token(stream, state))
  }
  None
}

///|
fn[T] call(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.matches(Call) {
    if !stream.matches(NamedArgs, consume=false) {
      state.java_script_arguments = true
      state.java_script_arguments_depth = 0
    }
    return Some("variable")
  }
  if stream.match_str("+#{", consume=false) {
    ignore(stream.advance())
    state.mixin_call_after = true
    return interpolation(stream, state)
  }
  None
}

///|
fn[T] call_arguments(stream : Stream[T], state : PugState[T]) -> String? {
  if state.mixin_call_after {
    state.mixin_call_after = false
    if !stream.matches(NamedArgs, consume=false) {
      state.java_script_arguments = true
      state.java_script_arguments_depth = 0
    }
    return Some(truthy)
  }
  None
}

///|
fn[T] each_continued(stream : Stream[T], state : PugState[T]) -> String? {
  if state.is_each {
    if stream.matches(In) {
      state.java_script_line = true
      state.is_each = false
      return Some("keyword")
    } else if stream.sol() || stream.eol() {
      state.is_each = false
    } else if stream.advance() {
      while !stream.matches(In, consume=false) && stream.advance() {

      }
      return Some("variable")
    }
  }
  None
}

///|
fn[T] word_or_tag(stream : Stream[T], state : PugState[T]) -> String? {
  let text = (stream.text)()
  let first = slice_offset(text, stream.pos)
  if at(text, first, "doctype") {
    stream.pos += line_end(text, first + 7) - first
    return Some("meta")
  }
  // The first word ends at a hyphen or colon, the same boundaries used by
  // the directive patterns. Ordinary tags can continue across either.
  let word_end = @lexer.take_while(text, first, @lexer.ascii_word)
  if word_end == first {
    guard unit(text, first) == Some('-') else { return None }
    let start = spaces(text, first + 1)
    let end = keyword_end(text, start, "each").max(
      keyword_end(text, start, "for"),
    )
    guard end > start else { return None }
    stream.pos += end - first
    state.is_each = true
    return Some("keyword")
  }
  let word = text[first:word_end]
  let mut end = word_end
  match word {
    "yield" | "default" => ()
    "case" | "mixin" | "if" | "unless" | "while" =>
      state.java_script_line = true
    "else" => {
      end = keyword_end(text, word_end, " if")
      state.java_script_line = true
    }
    "when" => {
      state.java_script_line = true
      state.java_script_line_excludes_colon = true
    }
    "extend" | "extends" | "include" => state.rest_of_line = "string"
    "append" | "prepend" => state.rest_of_line = "variable"
    "block" => {
      let next = spaces(text, word_end)
      end = keyword_end(text, next, "prepend").max(
        keyword_end(text, next, "append"),
      )
      state.rest_of_line = "variable"
    }
    "each" | "for" => state.is_each = true
    _ => {
      end = tag_end(text, word_end)
      let name = text[first:end]
      state.last_tag = if name.equal_ignore_ascii_case("script") {
        state.script_type = "application/javascript"
        "script"
      } else if name.equal_ignore_ascii_case("style") {
        "style"
      } else {
        ""
      }
      if unit(text, end) == Some('/') {
        end += 1
      }
      stream.pos += end - first
      return Some("tag")
    }
  }
  stream.pos += end - first
  Some("keyword")
}

///|
fn[T] filter(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.matches(FilterName) {
    let cur = stream.current()
    set_inner_mode(stream, state, Some(cur.clamped_view(start=1).to_owned()))
    return Some("atom")
  }
  None
}

///|
fn[T] attrs(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.peek() == Some('(') {
    ignore(stream.advance())
    state.is_attrs = true
    state.attrs_nest = []
    state.in_attribute_name = true
    state.boundary = @javascript.ExpressionBoundary::new()
    state.attribute_is_type = false
    return Some("punctuation")
  }
  None
}

///|
fn is_script_type_name(name : StringView) -> Bool {
  let start = @lexer.take_while_view(name, 0, @tokenizer.is_space)
  guard name.length() - start >= 4 else { return false }
  name[start] is ('t' | 'T') &&
  name[start + 1] is ('y' | 'Y') &&
  name[start + 2] is ('p' | 'P') &&
  name[start + 3] is ('e' | 'E') &&
  @lexer.take_while_view(name, start + 4, @tokenizer.is_space) == name.length()
}

///|
fn[T] attrs_continued(stream : Stream[T], state : PugState[T]) -> String? {
  if state.is_attrs {
    match attrs_nest(stream.peek()) {
      Some(n) => state.attrs_nest.push(n)
      None => ()
    }
    if state.attrs_nest.last() is Some(l) && stream.peek() == Some(l) {
      ignore(state.attrs_nest.pop())
    } else if stream.eat(')') {
      state.is_attrs = false
      return Some("punctuation")
    }
    if state.in_attribute_name && stream.matches(AttrName) {
      if stream.peek() == Some('=') || stream.peek() == Some('!') {
        state.in_attribute_name = false
        state.js_state = (state.fresh_js)()
        state.attribute_is_type = state.last_tag == "script" &&
          is_script_type_name(stream.current_view())
      }
      return Some("attribute")
    }
    let can_end = state.boundary.can_end()
    let tok = js_token(stream, state)
    if state.attribute_is_type && tok == Some("string") {
      state.script_type = stream.current()
    }
    if state.attrs_nest.is_empty() &&
      can_end &&
      tok is Some("string" | "variable" | "keyword") {
      state.in_attribute_name = true
      state.boundary = @javascript.ExpressionBoundary::new()
      stream.pos -= stream.current_width()
      return attrs_continued(stream, state)
    }
    state.boundary.push(stream.current_view(), tok)
    return or_true(tok)
  }
  None
}

///|
fn[T] attributes_block(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.matches(Attributes) {
    state.java_script_arguments = true
    state.java_script_arguments_depth = 0
    return Some("keyword")
  }
  None
}

///|
fn[T] comment(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.matches(Comment) {
    state.indent_of = (stream.indentation)()
    state.indent_token = Some("comment")
    return Some("comment")
  }
  None
}

///|
fn[T] text(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.matches(Text) {
    return Some("string")
  }
  if stream.matches(Html, consume=false) {
    // html string
    set_inner_mode(stream, state, Some("htmlmixed"))
    state.inner_mode_for_line = true
    return inner_mode(stream, state, true)
  }
  None
}

///|
fn[T] dot(stream : Stream[T], state : PugState[T]) -> String? {
  if stream.eat('.') {
    let mut inner = None
    let script_type = state.script_type.to_lower()
    if state.last_tag == "script" && script_type.contains("javascript") {
      inner = Some(
        script_type.replace_all(old="\"", new="").replace_all(old="'", new=""),
      )
    } else if state.last_tag == "style" {
      inner = Some("css")
    }
    set_inner_mode(stream, state, inner)
    return Some("dot")
  }
  None
}

///|
fn[T] set_inner_mode(
  stream : Stream[T],
  state : PugState[T],
  mode : String?,
) -> Unit {
  let inner = match mode {
    Some(name) => (state.resolve)(name)
    None => None
  }
  state.indent_of = (stream.indentation)()
  if inner is Some(_) {
    state.inner_mode = inner
  } else {
    state.indent_token = Some("string")
  }
}

///|
fn[T] inner_mode(
  stream : Stream[T],
  state : PugState[T],
  force : Bool,
) -> String? {
  let indentation = (stream.indentation)()
  if indentation > state.indent_of ||
    (state.inner_mode_for_line && !stream.sol()) ||
    force {
    match state.inner_mode {
      Some(m) => {
        let inner_state = match state.inner_state {
          Some(s) => s
          None => {
            let s = m(indentation)
            state.inner_state = Some(s)
            s
          }
        }
        // A parent may have consumed the indentation before delegating. The
        // hidden offset depends only on this line's prefix and tab stops.
        let columns = (state.indent_of + 2).min(indentation).max(0)
        let origin = (stream.hidden)(columns)
        return or_true((stream.child)(inner_state, stream, Some(origin)))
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
fn[T] rest_of_line(stream : Stream[T], state : PugState[T]) -> String? {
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
fn[T] token_steps() -> Array[(Stream[T], PugState[T]) -> String?] {
  [
    (s, st) => inner_mode(s, st, false),
    rest_of_line,
    interpolation_continued,
    each_continued,
    attrs_continued,
    java_script,
    java_script_arguments,
    call_arguments,
    interpolation,
    call,
    word_or_tag,
    filter,
    (s, st) => {
      if s.matches(Code) {
        st.java_script_line = true
        return Some("punctuation")
      }
      None
    },
    (s, _) => if s.matches(Id) { Some("builtin") } else { None },
    (s, _) => if s.matches(ClassName) { Some("qualifier") } else { None },
    attrs,
    attributes_block,
    (s, _) => if s.sol() && s.eat_space() { Some("indent") } else { None },
    text,
    comment,
    (s, _) => if s.matches(Colon) { Some("colon") } else { None },
    dot,
  ]
}

///|
pub fn[T] PugState::new(
  fresh_js : () -> T,
  resolve : (String) -> ((Int32) -> T)?,
) -> PugState[T] {
  {
    fresh_js,
    resolve,
    steps: token_steps(),
    java_script_line: false,
    java_script_line_excludes_colon: false,
    java_script_arguments: false,
    java_script_arguments_depth: 0,
    is_interpolating: false,
    interpolation_nesting: 0,
    js_state: fresh_js(),
    rest_of_line: "",
    is_each: false,
    last_tag: "",
    script_type: "",
    is_attrs: false,
    attrs_nest: [],
    in_attribute_name: true,
    attribute_is_type: false,
    boundary: @javascript.ExpressionBoundary::new(),
    indent_of: infinity,
    indent_token: Some(""),
    inner_mode: None,
    inner_state: None,
    inner_mode_for_line: false,
    mixin_call_after: false,
  }
}

///|
fn[T] PugState::token(self : PugState[T], stream : Stream[T]) -> String? {
  for step in self.steps {
    match step(stream, self) {
      Some(t) if t != "" => return if t == truthy { None } else { Some(t) }
      _ => ()
    }
  }
  ignore(stream.advance())
  None
}

///|
/// Copy child states and nested attributes for an editor fork. Factories and token rules remain shared, and the transient mixin flag resets.
pub fn[T] PugState::copy_for_editor(
  self : PugState[T],
  copy : (T) -> T,
) -> PugState[T] {
  {
    ..self,
    js_state: copy(self.js_state),
    inner_state: if self.inner_mode is Some(_) {
      self.inner_state.map(copy)
    } else {
      None
    },
    attrs_nest: self.attrs_nest.copy(),
    boundary: self.boundary.copy(),
    mixin_call_after: false,
  }
}

///|
/// Read a single Pug token with the host’s live text, indentation and filter cursor.
pub fn[T] PugState::read_raw(
  self : PugState[T],
  text : () -> String,
  start : Int32,
  pos : Int32,
  origin : () -> Int32,
  indentation : () -> Int32,
  hidden : (Int32) -> Int32,
  child : (T, Int32, Int32, Int32?) -> (Int32, Int32, String?),
) -> (Int32, Int32, String?) {
  let stream : Stream[T] = {
    text,
    start,
    pos,
    origin,
    indentation,
    hidden,
    child: (c, s, o) => {
      let (start, pos, style) = child(c, s.start, s.pos, o)
      s.start = start
      s.pos = pos
      style
    },
  }
  let style = self.token(stream)
  (stream.start, stream.pos, style)
}
