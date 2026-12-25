// Soy (Closure Templates) mode (port of mode/soy/soy.js).

///|
priv struct TagInfo {
  no_end_tag : Bool
  soy_state : String?
  variable_scope : Bool
  reduce_indent : Bool
}

///|
fn info(
  no_end_tag~ : Bool = false,
  soy_state? : String,
  variable_scope~ : Bool = false,
  reduce_indent~ : Bool = false,
) -> TagInfo {
  { no_end_tag, soy_state, variable_scope, reduce_indent, }
}

///|
let param_data : TagInfo = info(no_end_tag=true, soy_state="param-def")

///|
let tag_list : Array[(String, TagInfo)] = [
  ("alias", info(no_end_tag=true)),
  ("delpackage", info(no_end_tag=true)),
  ("namespace", info(no_end_tag=true, soy_state="namespace-def")),
  ("@attribute", param_data),
  ("@attribute?", param_data),
  ("@param", param_data),
  ("@param?", param_data),
  ("@inject", param_data),
  ("@inject?", param_data),
  ("@state", param_data),
  ("template", info(soy_state="templ-def", variable_scope=true)),
  ("extern", info(soy_state="param-def")),
  ("export", info(soy_state="export")),
  ("literal", info()),
  ("msg", info()),
  ("fallbackmsg", info(no_end_tag=true, reduce_indent=true)),
  ("select", info()),
  ("plural", info()),
  ("let", info(soy_state="var-def")),
  ("if", info()),
  ("javaimpl", info()),
  ("jsimpl", info()),
  ("elseif", info(no_end_tag=true, reduce_indent=true)),
  ("else", info(no_end_tag=true, reduce_indent=true)),
  ("switch", info()),
  ("case", info(no_end_tag=true, reduce_indent=true)),
  ("default", info(no_end_tag=true, reduce_indent=true)),
  ("foreach", info(variable_scope=true, soy_state="for-loop")),
  ("ifempty", info(no_end_tag=true, reduce_indent=true)),
  ("for", info(variable_scope=true, soy_state="for-loop")),
  ("call", info(soy_state="templ-ref")),
  ("param", info(soy_state="param-ref")),
  ("print", info(no_end_tag=true)),
  ("deltemplate", info(soy_state="templ-def", variable_scope=true)),
  ("delcall", info(soy_state="templ-ref")),
  ("log", info()),
  ("element", info(variable_scope=true)),
  ("velog", info()),
  ("const", info(soy_state="const-def")),
]

///|
let tags : Map[String, TagInfo] = Map::from_array(tag_list)

///|
/// Names inherited from `Object.prototype`, which the original's `tags`
/// lookup also finds (as tags without properties).
let proto_names : Array[String] = [
  "constructor", "__proto__", "toString", "toLocaleString", "valueOf", "hasOwnProperty",
  "isPrototypeOf", "propertyIsEnumerable", "__defineGetter__", "__defineSetter__",
  "__lookupGetter__", "__lookupSetter__",
]

///|
fn tag_info(name : String) -> TagInfo? {
  match tags.get(name) {
    Some(t) => Some(t)
    None => if proto_names.contains(name) { Some(info()) } else { None }
  }
}

///|
let indenting_tags : Array[String] = tag_list
  .filter(t => !t.1.no_end_tag || t.1.reduce_indent)
  .map(t => t.0)

///|
priv struct Vars {
  element : String
  next : Vars?
}

///|
fn contains(list : Vars?, element : String) -> Bool {
  let mut l = list
  while l is Some(v) {
    if v.element == element {
      return true
    }
    l = v.next
  }
  false
}

///|
fn prepend(list : Vars?, element : String) -> Vars? {
  Some({ element, next: list, })
}

///|
/// Data for an open soy tag.
priv struct Context {
  previous_context : Context?
  tag : String
  kind : String?
  scope : Vars?
}

///|
pub(all) struct Config[T] {
  indent_unit : Int32
  child : (String) -> T
  indent : (T, String, String) -> Int32??
}

///|
struct Model[T] {
  conf : Config[T]
  mut tag : String?
  soy_state : Array[String]
  mut variables : Vars?
  mut indent : Int32
  mut quote_kind : String?
  mut context : Context?
  mut lookup_variables : Bool
  local_states : Array[T]
}

///|
#alias(new, pending_deprecated="Use `Model(...)` instead")
pub fn[T] Model::Model(conf : Config[T]) -> Model[T] {
  {
    conf,
    tag: None,
    soy_state: [],
    variables: prepend(None, "ij"),
    indent: 0,
    quote_kind: None,
    context: None,
    lookup_variables: true,
    local_states: [(conf.child)("html")],
  }
}

///|
fn Stream::match_attribute(stream : Stream, call~ : Bool) -> Bool {
  let line = stream.string
  let from = slice_index(line, stream.pos)
  if stream.lookahead.failed_attribute is Some((kind, lo, hi)) &&
    kind == call &&
    lo <= from &&
    from < hi {
    return false
  }
  let end = @lexer.take_while(line, from, c => {
    @lexer.ascii_word(c) || c == '?' || (call && c == '-')
  })
  guard end > from else { return false }
  guard line.get(end) == Some('=') else {
    stream.lookahead.failed_attribute = Some((call, from, end))
    return false
  }
  stream.pos += end - from
  true
}

///|
fn[T] last_soy(state : Model[T]) -> String? {
  state.soy_state.last()
}

///|
fn[T] last_local(state : Model[T]) -> T {
  state.local_states.last().unwrap()
}

///|
type LocalRead[T] = (T, Int32, Int32) -> (Int32, String?)

///|
fn[T] token_until(
  stream : Stream,
  state : Model[T],
  literal : Bool,
  read : LocalRead[T],
) -> String? {
  if stream.sol() && state.indent > 0 {
    let from = stream.pos
    while stream.pos - from < state.indent &&
          stream.string.get(stream.pos) is Some(c) &&
          @tokenizer.is_space(c) {
      stream.pos += 1
    }
    if stream.pos > from {
      return None
    }
  }
  let from = slice_index(stream.string, stream.pos)
  let end = match stream.lookahead.boundary {
    Some((kind, begin, end)) if kind == literal && from >= begin && from <= end =>
      end
    _ => {
      let end = boundary(stream.string, from, literal)
      stream.lookahead.boundary = Some((literal, from, end))
      end
    }
  }
  // StringStream matches on a normalized suffix but cuts the original line
  // using its signed cursor plus the match index.
  let limit = if end == stream.string.length() {
    end
  } else {
    slice_index(stream.string, stream.pos + (end - from))
  }
  let (next, style) = read(last_local(state), limit, state.indent)
  stream.pos = next
  style
}

///|
fn[T] popcontext(state : Model[T]) -> Unit {
  match state.context {
    None => ()
    Some(c) => {
      if c.scope is Some(_) {
        state.variables = c.scope
      }
      state.context = c.previous_context
    }
  }
}

///|
/// Reference a variable `name` in `list`. Let `loose` be truthy to ignore
/// missing identifiers.
fn ref_(list : Vars?, name : String, loose : Bool) -> String {
  if contains(list, name) {
    "variable-2"
  } else if loose {
    "variable"
  } else {
    "variable-2 error"
  }
}

///|
/// The leading slash is syntax. Keep a view so inspecting a closing tag
/// never copies the name while reading its attributes.
fn tag_name(spelling : String) -> StringView {
  if spelling.has_prefix("/") {
    spelling[1:]
  } else {
    spelling[:]
  }
}

///|
fn new_context(prev : Context?, tag : String, scope : Vars?) -> Context? {
  Some({ previous_context: prev, tag, kind: None, scope, })
}

///|
fn[T] expression(stream : Stream, state : Model[T]) -> String? {
  if stream.matches(ListOpen) {
    state.soy_state.push("list-literal")
    state.context = new_context(state.context, "list-literal", state.variables)
    state.lookup_variables = false
    return None
  } else if stream.matches(Map) {
    state.soy_state.push("map-literal")
    return Some("keyword")
  } else if stream.matches(Record) {
    state.soy_state.push("record-literal")
    return Some("keyword")
  } else if stream.matches(Callee) {
    return Some("variable callee")
  } else if stream.match_re(Quote) is Some(m) {
    state.soy_state.push("string")
    state.quote_kind = Some(m.text)
    return Some("string")
  } else if stream.matches(OpenParen) {
    state.soy_state.push("open-parentheses")
    return None
  } else if stream.matches(Atom) || stream.matches(Hex) || stream.matches(Num) {
    return Some("atom")
  } else if stream.matches(Operator) {
    // Tokenize filter, binary, null propagator, and equality operators.
    return Some("operator")
  } else if stream.match_re(Var) is Some(m) {
    return Some(
      ref_(state.variables, m.capture.unwrap_or(""), !state.lookup_variables),
    )
  } else if stream.match_re(Word) is Some(m) {
    return if m.text is ("as" | "and" | "or" | "not" | "in" | "if") {
      Some("keyword")
    } else {
      None
    }
  }
  stream.next()
  None
}

///|
fn Stream::line_comment(stream : Stream) -> Bool {
  let line = stream.string
  let from = slice_index(line, stream.pos)
  let begin = if line.get(from) is Some(c) && @tokenizer.is_space(c) {
    match stream.lookahead.comment_gap {
      Some((a, b)) if a <= from && from < b => b
      _ => {
        let b = @tokenizer.whitespace_end(line, from)
        stream.lookahead.comment_gap = Some((from, b))
        b
      }
    }
  } else if stream.sol() {
    from
  } else {
    return false
  }
  if at(line, begin, "//") {
    let end = @lexer.take_while(line, begin + 2, c => !terminator(c))
    stream.pos += end - from
    true
  } else {
    false
  }
}

///|
fn[T] token(stream : Stream, state : Model[T], read : LocalRead[T]) -> String? {
  let conf = state.conf
  let indent_unit = conf.indent_unit
  match last_soy(state) {
    Some("comment") => {
      if stream.matches(CommentEnd) {
        ignore(state.soy_state.pop())
      } else {
        stream.skip_to_end()
      }
      if state.context is None || state.context.unwrap().scope is None {
        let current = stream.current()
        each_param(current, name => {
          state.variables = prepend(state.variables, name)
        })
      }
      return Some("comment")
    }
    Some("string") => {
      match stream.match_re(Quoted) {
        None => stream.skip_to_end()
        Some(m) =>
          if m.capture == state.quote_kind {
            state.quote_kind = None
            ignore(state.soy_state.pop())
          }
      }
      return Some("string")
    }
    _ => ()
  }
  if last_soy(state) != Some("literal") {
    if stream.matches(BlockComment) {
      state.soy_state.push("comment")
      return Some("comment")
    } else if stream.line_comment() {
      return Some("comment")
    }
  }
  match last_soy(state) {
    Some("templ-def") => {
      if stream.matches(TemplDef) {
        ignore(state.soy_state.pop())
        return Some("def")
      }
      stream.next()
      return None
    }
    Some("templ-ref") => {
      match stream.match_re(TemplRef) {
        Some(m) => {
          ignore(state.soy_state.pop())
          // If the first character is '.', it can only be a cur template.
          if m.text.get(0) == Some(46) {
            return Some("variable-2")
          }
          return Some("variable")
        }
        None => ()
      }
      match stream.match_re(Var) {
        Some(m) => {
          ignore(state.soy_state.pop())
          return Some(
            ref_(
              state.variables,
              m.capture.unwrap_or(""),
              !state.lookup_variables,
            ),
          )
        }
        None => ()
      }
      stream.next()
      return None
    }
    Some("namespace-def") => {
      if stream.matches(Namespace) {
        ignore(state.soy_state.pop())
        return Some("variable")
      }
      stream.next()
      return None
    }
    Some("param-def") => {
      if stream.matches(Star) {
        ignore(state.soy_state.pop())
        state.soy_state.push("param-type")
        return Some("type")
      }
      match stream.match_re(Word) {
        Some(m) => {
          state.variables = prepend(state.variables, m.text)
          ignore(state.soy_state.pop())
          state.soy_state.push("param-type")
          return Some("def")
        }
        None => ()
      }
      stream.next()
      return None
    }
    Some("param-ref") => {
      if stream.matches(Word) {
        ignore(state.soy_state.pop())
        return Some("property")
      }
      stream.next()
      return None
    }
    Some("open-parentheses") => {
      if stream.matches(CloseParen) {
        ignore(state.soy_state.pop())
        return None
      }
      return expression(stream, state)
    }
    Some("param-type") => {
      let peek_char = stream.peek_str()
      if peek_char != "" && "}]=>,".contains(peek_char) {
        ignore(state.soy_state.pop())
        return None
      } else if peek_char == "[" {
        state.soy_state.push("param-type-record")
        return None
      } else if peek_char == "(" {
        state.soy_state.push("param-type-template")
        return None
      } else if peek_char == "<" {
        state.soy_state.push("param-type-parameter")
        return None
      } else if stream.matches(ParamType) {
        return Some("type")
      }
      stream.next()
      return None
    }
    Some("param-type-record") => {
      if stream.peek() == Some("]") {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(Word) {
        state.soy_state.push("param-type")
        return Some("property")
      }
      stream.next()
      return None
    }
    Some("param-type-parameter") => {
      if stream.matches(Gt) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(LtComma) {
        state.soy_state.push("param-type")
        return None
      }
      stream.next()
      return None
    }
    Some("param-type-template") => {
      if stream.matches(Gt) {
        ignore(state.soy_state.pop())
        state.soy_state.push("param-type")
        return None
      }
      if stream.matches(Word) {
        state.soy_state.push("param-type")
        return Some("def")
      }
      stream.next()
      return None
    }
    Some("var-def") => {
      match stream.match_re(Var) {
        Some(m) => {
          state.variables = prepend(state.variables, m.capture.unwrap_or(""))
          ignore(state.soy_state.pop())
          return Some("def")
        }
        None => ()
      }
      stream.next()
      return None
    }
    Some("for-loop") => {
      if stream.matches(In) {
        ignore(state.soy_state.pop())
        return Some("keyword")
      }
      if stream.peek() == Some("$") {
        state.soy_state.push("var-def")
        return None
      }
      stream.next()
      return None
    }
    Some("record-literal") => {
      if stream.matches(CloseParen) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(OpenComma) {
        state.soy_state.push("map-value")
        state.soy_state.push("record-key")
        return None
      }
      stream.next()
      return None
    }
    Some("map-literal") => {
      if stream.matches(CloseParen) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(OpenComma) {
        state.soy_state.push("map-value")
        state.soy_state.push("map-value")
        return None
      }
      stream.next()
      return None
    }
    Some("list-literal") => {
      if stream.match_str("]") {
        ignore(state.soy_state.pop())
        state.lookup_variables = true
        popcontext(state)
        return None
      }
      if stream.matches(For) {
        state.lookup_variables = true
        state.soy_state.push("for-loop")
        return Some("keyword")
      }
      return expression(stream, state)
    }
    Some("record-key") => {
      if stream.matches(Word) {
        return Some("property")
      }
      if stream.matches(Colon) {
        ignore(state.soy_state.pop())
        return None
      }
      stream.next()
      return None
    }
    Some("map-value") => {
      if stream.peek() == Some(")") ||
        stream.peek() == Some(",") ||
        stream.matches(ColonParen) {
        ignore(state.soy_state.pop())
        return None
      }
      return expression(stream, state)
    }
    Some("import") => {
      if stream.eat(";") is Some(_) {
        ignore(state.soy_state.pop())
        state.indent -= 2 * indent_unit
        return None
      }
      if stream.matches(ImportAs) {
        return Some("variable")
      }
      match stream.match_re(Word) {
        Some(m) =>
          return if m.text is ("from" | "as") {
            Some("keyword")
          } else {
            Some("def")
          }
        None => ()
      }
      match stream.match_re(Quote) {
        Some(m) => {
          state.soy_state.push("string")
          state.quote_kind = Some(m.text)
          return Some("string")
        }
        None => ()
      }
      stream.next()
      return None
    }
    Some("tag") => {
      if stream.matches(TagClose) {
        let self_closed = stream.current() == "/}"
        if self_closed && state.tag is Some(t) && !t.has_prefix("/") {
          popcontext(state)
        }
        if state.tag == Some("/template") || state.tag == Some("/deltemplate") {
          state.variables = prepend(None, "ij")
          state.indent = 0
        } else {
          let indenting = match state.tag {
            Some(t) => indenting_tags.contains(t)
            None => false
          }
          state.indent -= indent_unit *
            (if self_closed || !indenting { 2 } else { 1 })
        }
        ignore(state.soy_state.pop())
        return Some("keyword")
      } else if stream.match_attribute(call=false) {
        match state.context {
          Some(context) if stream.current() == "kind" &&
            tag_name(state.tag.unwrap_or("")) == context.tag[:] =>
            match stream.match_re(Kind, consume=false) {
              Some(m) => {
                let kind = m.capture.unwrap_or("")
                state.context = Some({ ..context, kind: Some(kind), })
                let cur = last_local(state)
                state.indent += (conf.indent)(cur, "", "")
                  .bind(x => x)
                  .unwrap_or(0)
                state.local_states.push((conf.child)(kind))
              }
              None => ()
            }
          _ => ()
        }
        return Some("attribute")
      }
      return expression(stream, state)
    }
    Some("template-call-expression") => {
      if stream.match_attribute(call=true) {
        return Some("attribute")
      } else if stream.eat(">") is Some(_) {
        ignore(state.soy_state.pop())
        return Some("keyword")
      } else if stream.eat("/>") is Some(_) {
        ignore(state.soy_state.pop())
        return Some("keyword")
      }
      return expression(stream, state)
    }
    Some("literal") => {
      if stream.match_str("{/literal}", consume=false) {
        ignore(state.soy_state.pop())
        return token(stream, state, read)
      }
      return token_until(stream, state, true, read)
    }
    Some("export") => {
      match stream.match_re(Word) {
        Some(m) => {
          ignore(state.soy_state.pop())
          if m.text == "const" {
            state.soy_state.push("const-def")
            return Some("keyword")
          } else if m.text == "extern" {
            state.soy_state.push("param-def")
            return Some("keyword")
          }
        }
        None => stream.next()
      }
      return None
    }
    Some("const-def") => {
      if stream.matches(Word) {
        ignore(state.soy_state.pop())
        return Some("def")
      }
      stream.next()
      return None
    }
    _ => ()
  }
  if stream.match_str("{literal}") {
    state.indent += indent_unit
    state.soy_state.push("literal")
    state.context = new_context(state.context, "literal", state.variables)
    return Some("keyword")
    // A tag-keyword must be followed by whitespace, comment or a closing tag.
  } else if stream.match_re(TagOpen) is Some(m) {
    let prev_tag = state.tag
    let stag = m.capture.unwrap_or("")
    state.tag = Some(stag)
    let end_tag = stag.get(0) == Some(47)
    let indenting_tag = tag_info(stag) is Some(_)
    let tag_name = if end_tag { stag[1:].to_owned() } else { stag }
    let tag = tag_info(tag_name)
    if stag != "/switch" {
      let reduce = match tag {
        Some(t) => t.reduce_indent
        None => false
      }
      state.indent += (if (end_tag || reduce) && prev_tag != Some("switch") {
          1
        } else {
          2
        }) *
        indent_unit
    }
    state.soy_state.push("tag")
    let mut tag_error = false
    match tag {
      Some(tag) =>
        if !end_tag {
          match tag.soy_state {
            Some(s) => state.soy_state.push(s)
            None => ()
          }
        }
      None => ()
    }
    match tag {
      Some(tag) =>
        // If a new tag, open a new context.
        if !tag.no_end_tag && (indenting_tag || !end_tag) {
          state.context = new_context(
            state.context,
            stag,
            if tag.variable_scope {
              state.variables
            } else {
              None
            },
          )
          // Otherwise close the current context.
        } else if end_tag {
          let is_balanced_for_extern = tag_name == "extern" &&
            (match state.context {
              Some(c) => c.tag == "export"
              None => false
            })
          match state.context {
            None => tag_error = true
            Some(c) =>
              if c.tag != tag_name && !is_balanced_for_extern {
                tag_error = true
              } else {
                if c.kind is Some(_) {
                  ignore(state.local_states.pop())
                  let cur = last_local(state)
                  state.indent -= (conf.indent)(cur, "", "")
                    .bind(x => x)
                    .unwrap_or(0)
                }
                popcontext(state)
              }
          }
        }
      None =>
        if end_tag {
          // Assume all tags with a closing tag are defined in the config.
          tag_error = true
        }
    }
    return Some((if tag_error { "error " } else { "" }) + "keyword")
    // Not a tag-keyword; it's an implicit print tag.
  } else if stream.eat("{") is Some(_) {
    state.tag = Some("print")
    state.indent += 2 * indent_unit
    state.soy_state.push("tag")
    return Some("keyword")
  } else if state.context is None && stream.sol() && stream.matches(Import) {
    state.soy_state.push("import")
    state.indent += 2 * indent_unit
    return Some("keyword")
  } else if stream.match_str("<{") {
    state.soy_state.push("template-call-expression")
    state.indent += 2 * indent_unit
    state.soy_state.push("tag")
    return Some("keyword")
  } else if stream.match_str("</>") {
    state.indent -= 1 * indent_unit
    return Some("keyword")
  }
  token_until(stream, state, false, read)
}

///|
pub fn[T] Model::indent(
  self : Model[T],
  text_after : String,
  line : String,
) -> Int32? {
  let state = self
  let indent_unit = state.conf.indent_unit
  let mut indent = state.indent
  let top = last_soy(state)
  if top == Some("comment") {
    return None
  }
  if top == Some("literal") {
    if indent_test(LiteralAfter, text_after) {
      indent -= indent_unit
    }
  } else {
    if indent_test(TemplateEnd, text_after) {
      return Some(0)
    }
    if indent_test(Dedent, text_after) {
      indent -= indent_unit
    }
    if state.tag != Some("switch") && indent_test(Case, text_after) {
      indent -= indent_unit
    }
    if indent_test(SwitchEnd, text_after) {
      indent -= indent_unit
    }
  }
  let cur = last_local(state)
  if indent != 0 && (state.conf.indent)(cur, text_after, line) is Some(hint) {
    match hint {
      Some(i) => indent += i
      None => return None
    }
  }
  Some(indent)
}

///|
pub fn[T] Model::copy(self : Model[T], copy_child : (T) -> T) -> Model[T] {
  {
    ..self,
    soy_state: self.soy_state.copy(),
    local_states: self.local_states.map(copy_child),
  }
}

///|
pub fn[T] Model::active_child(self : Model[T]) -> T? {
  if self.soy_state.length() > 0 && last_soy(self) != Some("literal") {
    None
  } else {
    Some(last_local(self))
  }
}

///|
/// Read a raw callback. An embedded child sees the current position, visible end
/// and virtual indentation origin chosen by the Soy grammar.
pub fn[T] Model::read_token(
  self : Model[T],
  lookahead : Lookahead,
  start : Int32,
  pos : Int32,
  line_start : Int32,
  slice : (Int32, Int32) -> String,
  child : (T, Int32, Int32, Int32) -> (Int32, String?),
) -> (Int32, String?) {
  let cursor : Stream = {
    string: lookahead.line,
    start,
    pos,
    line_start,
    lookahead,
    slice,
  }
  let style = token(cursor, self, (item, limit, hidden) => {
    child(item, cursor.pos, limit, hidden)
  })
  (cursor.pos, style)
}

///|
pub fn hint_words() -> Array[String] {
  let words = tag_list.map(tag => tag.0)
  words.push("css")
  words.push("debugger")
  words
}
