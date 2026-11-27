// Soy (Closure Templates) mode (port of mode/soy/soy.js).

///|
using @js {type RegExp}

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
  mut kind : String?
  scope : Vars?
}

///|
priv struct LocalState {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct Conf {
  indent_unit : Int32
  html : @mode.Mode
  text : @mode.Mode
  css : @mode.Mode
  js : @mode.Mode
}

///|
fn Conf::kind_mode(self : Conf, kind : String) -> @mode.Mode {
  match kind {
    "html" => self.html
    "attributes" | "text" | "uri" | "trusted_resource_uri" => self.text
    "css" => self.css
    "js" => self.js
    _ => self.html
  }
}

///|
priv struct SoyState {
  conf : Conf
  mut tag : String?
  soy_state : Array[String]
  mut variables : Vars?
  mut indent : Int32
  mut quote_kind : String?
  mut context : Context?
  mut lookup_variables : Bool
  local_states : Array[LocalState]
}

///|
fn last_soy(state : SoyState) -> String? {
  state.soy_state.last()
}

///|
fn last_local(state : SoyState) -> LocalState {
  state.local_states[state.local_states.length() - 1]
}

///|
/// The inner mode's indentation, for adjusting `state.indent`. (A Pass
/// result, which the original would concatenate as a string, counts as 0.)
fn local_indent(ls : LocalState, text_after : String, line : String) -> Int32 {
  if ls.mode.has_indent {
    ls.state.indent(text_after, line).unwrap_or(0)
  } else {
    0
  }
}

///|
let space_re : RegExp = RegExp::new("\\s")

///|
fn token_until(
  stream : @mode.StringStream,
  state : SoyState,
  until_re : RegExp,
) -> String? {
  if stream.sol() {
    let mut indent = 0
    while indent < state.indent {
      if stream.eat_re(space_re) is None {
        break
      }
      indent += 1
    }
    if indent != 0 {
      return None
    }
  }
  let old_string = stream.string
  match
    until_re.exec(@js.str_slice(old_string, stream.pos, old_string.length())) {
    Some(m) =>
      // We don't use backUp because it backs up just the position, not the
      // state.
      stream.string = @js.str_slice(old_string, 0, stream.pos + m.index)
    None => ()
  }
  let result = stream.hide_first_chars(state.indent, () => {
    let cur = last_local(state)
    cur.state.token(stream)
  })
  stream.string = old_string
  result
}

///|
fn popcontext(state : SoyState) -> Unit {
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
fn new_context(prev : Context?, tag : String, scope : Vars?) -> Context? {
  Some({ previous_context: prev, tag, kind: None, scope, })
}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
let list_open_re : RegExp = re("[[]")

///|
let map_re : RegExp = re("\\bmap(?=\\()")

///|
let record_re : RegExp = re("\\brecord(?=\\()")

///|
let callee_re : RegExp = re("([\\w]+)(?=\\()")

///|
let quote_re : RegExp = re("^[\"']")

///|
let open_paren_re : RegExp = re("^[(]")

///|
let atom_re : RegExp = re("(null|true|false)(?!\\w)")

///|
let hex_re : RegExp = re("0x([0-9a-fA-F]{2,})")

///|
let num_re : RegExp = re("-?([0-9]*[.])?[0-9]+(e[0-9]*)?")

///|
let operator_re : RegExp = re("(\\||[+\\-*\\/%]|[=!]=|\\?:|[<>]=?)")

///|
let var_re : RegExp = re("^\\$([\\w]+)")

///|
let word_re : RegExp = re("^\\w+")

///|
let expr_keyword_re : RegExp = re("^(?:as|and|or|not|in|if)$")

///|
fn expression(stream : @mode.StringStream, state : SoyState) -> String? {
  if stream.matches(list_open_re) {
    state.soy_state.push("list-literal")
    state.context = new_context(state.context, "list-literal", state.variables)
    state.lookup_variables = false
    return None
  } else if stream.matches(map_re) {
    state.soy_state.push("map-literal")
    return Some("keyword")
  } else if stream.matches(record_re) {
    state.soy_state.push("record-literal")
    return Some("keyword")
  } else if stream.matches(callee_re) {
    return Some("variable callee")
  } else if stream.match_re(quote_re) is Some(m) {
    state.soy_state.push("string")
    state.quote_kind = Some(m.text())
    return Some("string")
  } else if stream.matches(open_paren_re) {
    state.soy_state.push("open-parentheses")
    return None
  } else if stream.matches(atom_re) ||
    stream.matches(hex_re) ||
    stream.matches(num_re) {
    return Some("atom")
  } else if stream.matches(operator_re) {
    // Tokenize filter, binary, null propagator, and equality operators.
    return Some("operator")
  } else if stream.match_re(var_re) is Some(m) {
    return Some(
      ref_(state.variables, m.group(1).unwrap_or(""), !state.lookup_variables),
    )
  } else if stream.match_re(word_re) is Some(m) {
    return if expr_keyword_re.matches(m.text()) {
      Some("keyword")
    } else {
      None
    }
  }
  ignore(stream.next())
  None
}

///|
let comment_end_re : RegExp = re("^.*?\\*\\/")

///|
let param_re : RegExp = RegExp::new("@param\\??\\s+(\\S+)", flags="g")

///|
let string_re : RegExp = re("^.*?([\"']|\\\\[\\s\\S])")

///|
let block_comment_re : RegExp = re("^\\/\\*")

///|
let sol_comment_re : RegExp = re("^\\s*\\/\\/.*")

///|
let line_comment_re : RegExp = re("^\\s+\\/\\/.*")

///|
let templ_def_re : RegExp = re("^\\.?([\\w]+(?!\\.[\\w]+)*)")

///|
let templ_ref_re : RegExp = re("(\\.?[a-zA-Z_][a-zA-Z_0-9]+)+")

///|
let namespace_re : RegExp = re("^\\.?([\\w\\.]+)")

///|
let star_re : RegExp = re("^\\*")

///|
let close_paren_re : RegExp = re("[)]")

///|
let param_type_re : RegExp = re("^([\\w]+|[?])")

///|
let gt_re : RegExp = re("^[>]")

///|
let lt_comma_re : RegExp = re("^[<,]")

///|
let gt_any_re : RegExp = re("[>]")

///|
let in_re : RegExp = re("\\bin\\b")

///|
let close_paren_start_re : RegExp = re("^[)]")

///|
let open_comma_re : RegExp = re("[(,]")

///|
let for_re : RegExp = re("\\bfor\\b")

///|
let word_any_re : RegExp = re("[\\w]+")

///|
let colon_re : RegExp = re("^[:]")

///|
let colon_paren_re : RegExp = re("^[:)]")

///|
let import_as_re : RegExp = re("\\w+(?=\\s+as\\b)")

///|
let w_re : RegExp = re("\\w+")

///|
let from_as_re : RegExp = re("\\b(from|as)\\b")

///|
let tag_close_re : RegExp = re("^\\/?}")

///|
let attr_re : RegExp = re("^([\\w?]+)(?==)")

///|
let kind_re : RegExp = re("^=\"([^\"]+)")

///|
let call_attr_re : RegExp = re("^([\\w-?]+)(?==)")

///|
let literal_end_re : RegExp = re("\\{\\/literal}")

///|
let tag_open_re : RegExp = re("^\\{([/@\\\\]?\\w+\\??)(?=$|[\\s}]|\\/[/*])")

///|
let import_re : RegExp = re("import\\b")

///|
let until_re : RegExp = re("\\{|\\s+\\/\\/|\\/\\*")

///|
fn token(stream : @mode.StringStream, state : SoyState) -> String? {
  let conf = state.conf
  let indent_unit = conf.indent_unit
  match last_soy(state) {
    Some("comment") => {
      if stream.matches(comment_end_re) {
        ignore(state.soy_state.pop())
      } else {
        stream.skip_to_end()
      }
      if state.context is None || state.context.unwrap().scope is None {
        let current = stream.current()
        param_re.set_last_index(0)
        while param_re.exec(current) is Some(m) {
          state.variables = prepend(state.variables, m.group(1).unwrap_or(""))
        }
      }
      return Some("comment")
    }
    Some("string") => {
      match stream.match_re(string_re) {
        None => stream.skip_to_end()
        Some(m) =>
          if m.group(1) == state.quote_kind {
            state.quote_kind = None
            ignore(state.soy_state.pop())
          }
      }
      return Some("string")
    }
    _ => ()
  }
  if last_soy(state) != Some("literal") {
    if stream.matches(block_comment_re) {
      state.soy_state.push("comment")
      return Some("comment")
    } else if stream.matches(
        if stream.sol() {
          sol_comment_re
        } else {
          line_comment_re
        },
      ) {
      return Some("comment")
    }
  }
  match last_soy(state) {
    Some("templ-def") => {
      if stream.matches(templ_def_re) {
        ignore(state.soy_state.pop())
        return Some("def")
      }
      ignore(stream.next())
      return None
    }
    Some("templ-ref") => {
      match stream.match_re(templ_ref_re) {
        Some(m) => {
          ignore(state.soy_state.pop())
          // If the first character is '.', it can only be a cur template.
          if @js.str_char_at(m.text(), 0) == "." {
            return Some("variable-2")
          }
          return Some("variable")
        }
        None => ()
      }
      match stream.match_re(var_re) {
        Some(m) => {
          ignore(state.soy_state.pop())
          return Some(
            ref_(
              state.variables,
              m.group(1).unwrap_or(""),
              !state.lookup_variables,
            ),
          )
        }
        None => ()
      }
      ignore(stream.next())
      return None
    }
    Some("namespace-def") => {
      if stream.matches(namespace_re) {
        ignore(state.soy_state.pop())
        return Some("variable")
      }
      ignore(stream.next())
      return None
    }
    Some("param-def") => {
      if stream.matches(star_re) {
        ignore(state.soy_state.pop())
        state.soy_state.push("param-type")
        return Some("type")
      }
      match stream.match_re(word_re) {
        Some(m) => {
          state.variables = prepend(state.variables, m.text())
          ignore(state.soy_state.pop())
          state.soy_state.push("param-type")
          return Some("def")
        }
        None => ()
      }
      ignore(stream.next())
      return None
    }
    Some("param-ref") => {
      if stream.matches(word_re) {
        ignore(state.soy_state.pop())
        return Some("property")
      }
      ignore(stream.next())
      return None
    }
    Some("open-parentheses") => {
      if stream.matches(close_paren_re) {
        ignore(state.soy_state.pop())
        return None
      }
      return expression(stream, state)
    }
    Some("param-type") => {
      let peek_char = stream.peek_str()
      if peek_char != "" && @js.str_index_of("}]=>,", peek_char, 0) != -1 {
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
      } else if stream.matches(param_type_re) {
        return Some("type")
      }
      ignore(stream.next())
      return None
    }
    Some("param-type-record") => {
      if stream.peek() == Some("]") {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(word_re) {
        state.soy_state.push("param-type")
        return Some("property")
      }
      ignore(stream.next())
      return None
    }
    Some("param-type-parameter") => {
      if stream.matches(gt_re) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(lt_comma_re) {
        state.soy_state.push("param-type")
        return None
      }
      ignore(stream.next())
      return None
    }
    Some("param-type-template") => {
      if stream.matches(gt_any_re) {
        ignore(state.soy_state.pop())
        state.soy_state.push("param-type")
        return None
      }
      if stream.matches(word_re) {
        state.soy_state.push("param-type")
        return Some("def")
      }
      ignore(stream.next())
      return None
    }
    Some("var-def") => {
      match stream.match_re(var_re) {
        Some(m) => {
          state.variables = prepend(state.variables, m.group(1).unwrap_or(""))
          ignore(state.soy_state.pop())
          return Some("def")
        }
        None => ()
      }
      ignore(stream.next())
      return None
    }
    Some("for-loop") => {
      if stream.matches(in_re) {
        ignore(state.soy_state.pop())
        return Some("keyword")
      }
      if stream.peek() == Some("$") {
        state.soy_state.push("var-def")
        return None
      }
      ignore(stream.next())
      return None
    }
    Some("record-literal") => {
      if stream.matches(close_paren_start_re) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(open_comma_re) {
        state.soy_state.push("map-value")
        state.soy_state.push("record-key")
        return None
      }
      ignore(stream.next())
      return None
    }
    Some("map-literal") => {
      if stream.matches(close_paren_start_re) {
        ignore(state.soy_state.pop())
        return None
      }
      if stream.matches(open_comma_re) {
        state.soy_state.push("map-value")
        state.soy_state.push("map-value")
        return None
      }
      ignore(stream.next())
      return None
    }
    Some("list-literal") => {
      if stream.match_str("]") {
        ignore(state.soy_state.pop())
        state.lookup_variables = true
        popcontext(state)
        return None
      }
      if stream.matches(for_re) {
        state.lookup_variables = true
        state.soy_state.push("for-loop")
        return Some("keyword")
      }
      return expression(stream, state)
    }
    Some("record-key") => {
      if stream.matches(word_any_re) {
        return Some("property")
      }
      if stream.matches(colon_re) {
        ignore(state.soy_state.pop())
        return None
      }
      ignore(stream.next())
      return None
    }
    Some("map-value") => {
      if stream.peek() == Some(")") ||
        stream.peek() == Some(",") ||
        stream.matches(colon_paren_re) {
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
      if stream.matches(import_as_re) {
        return Some("variable")
      }
      match stream.match_re(w_re) {
        Some(m) =>
          return if from_as_re.matches(m.text()) {
            Some("keyword")
          } else {
            Some("def")
          }
        None => ()
      }
      match stream.match_re(quote_re) {
        Some(m) => {
          state.soy_state.push("string")
          state.quote_kind = Some(m.text())
          return Some("string")
        }
        None => ()
      }
      ignore(stream.next())
      return None
    }
    Some("tag") => {
      let (end_tag, tag_name) = match state.tag {
        None => (true, "")
        Some(t) => {
          let end_tag = @js.str_char_at(t, 0) == "/"
          (end_tag, if end_tag { @js.str_slice(t, 1, t.length()) } else { t })
        }
      }
      if stream.matches(tag_close_re) {
        let self_closed = stream.current() == "/}"
        if self_closed && !end_tag {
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
      } else if stream.matches(attr_re) {
        match state.context {
          Some(context) if context.tag == tag_name && stream.current() == "kind" =>
            match stream.match_re(kind_re, consume=false) {
              Some(m) => {
                let kind = m.group(1).unwrap_or("")
                context.kind = Some(kind)
                let mode = conf.kind_mode(kind)
                let cur = last_local(state)
                state.indent += local_indent(cur, "", "")
                state.local_states.push({
                  mode,
                  state: @mode.start_state(mode),
                })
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
      if stream.matches(call_attr_re) {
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
        return token(stream, state)
      }
      return token_until(stream, state, literal_end_re)
    }
    Some("export") => {
      match stream.match_re(w_re) {
        Some(m) => {
          ignore(state.soy_state.pop())
          if m.text() == "const" {
            state.soy_state.push("const-def")
            return Some("keyword")
          } else if m.text() == "extern" {
            state.soy_state.push("param-def")
            return Some("keyword")
          }
        }
        None => ignore(stream.next())
      }
      return None
    }
    Some("const-def") => {
      if stream.matches(word_re) {
        ignore(state.soy_state.pop())
        return Some("def")
      }
      ignore(stream.next())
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
  } else if stream.match_re(tag_open_re) is Some(m) {
    let prev_tag = state.tag
    let stag = m.group(1).unwrap_or("")
    state.tag = Some(stag)
    let end_tag = @js.str_char_at(stag, 0) == "/"
    let indenting_tag = tag_info(stag) is Some(_)
    let tag_name = if end_tag {
      @js.str_slice(stag, 1, stag.length())
    } else {
      stag
    }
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
                  state.indent -= local_indent(cur, "", "")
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
  } else if state.context is None && stream.sol() && stream.matches(import_re) {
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
  token_until(stream, state, until_re)
}

///|
let literal_after_re : RegExp = re("^\\{\\/literal}")

///|
let template_end_re : RegExp = re("^\\s*\\{\\/(template|deltemplate)\\b")

///|
let dedent_re : RegExp = re("^\\{(\\/|(fallbackmsg|elseif|else|ifempty)\\b)")

///|
let case_re : RegExp = re("^\\{(case|default)\\b")

///|
let switch_end_re : RegExp = re("^\\{\\/switch\\b")

///|
impl @mode.ModeState for SoyState with fn copy(self) {
  {
    ..self,
    soy_state: self.soy_state.copy(),
    local_states: self.local_states.map(ls => {
      mode: ls.mode,
      state: @mode.copy_state(ls.state),
    }),
  }
}

///|
impl @mode.ModeState for SoyState with fn token(self, stream) {
  token(stream, self)
}

///|
impl @mode.ModeState for SoyState with fn indent(self, text_after, line) {
  let state = self
  let indent_unit = state.conf.indent_unit
  let mut indent = state.indent
  let top = last_soy(state)
  if top == Some("comment") {
    return None
  }
  if top == Some("literal") {
    if literal_after_re.matches(text_after) {
      indent -= indent_unit
    }
  } else {
    if template_end_re.matches(text_after) {
      return Some(0)
    }
    if dedent_re.matches(text_after) {
      indent -= indent_unit
    }
    if state.tag != Some("switch") && case_re.matches(text_after) {
      indent -= indent_unit
    }
    if switch_end_re.matches(text_after) {
      indent -= indent_unit
    }
  }
  let cur = last_local(state)
  if indent != 0 && cur.mode.has_indent {
    match cur.state.indent(text_after, line) {
      Some(i) => indent += i
      None => return None
    }
  }
  Some(indent)
}

///|
impl @mode.ModeState for SoyState with fn inner_mode(self) {
  if self.soy_state.length() > 0 && last_soy(self) != Some("literal") {
    None
  } else {
    let ls = last_local(self)
    Some((ls.mode, ls.state))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("soy", (config, _) => {
    let text_mode = @mode.get_mode(config, @mode.ModeSpec::new("text/plain"))
    let conf : Conf = {
      indent_unit: config.indent_unit,
      html: @mode.get_mode(
        config,
        @mode.ModeSpec::new("text/html", options={
          "multilineTagIndentFactor": 2,
          "multilineTagIndentPastTag": false,
          "allowMissingTagName": true,
        }),
      ),
      text: text_mode,
      css: @mode.get_mode(config, @mode.ModeSpec::new("text/css")),
      js: @mode.get_mode(
        config,
        @mode.ModeSpec::new("text/javascript", options={
          "statementIndent": Json::number((2 * config.indent_unit).to_double()),
        }),
      ),
    }
    @mode.Mode::new(
      "soy",
      _ => {
        let st : SoyState = {
          conf,
          tag: None,
          soy_state: [],
          variables: prepend(None, "ij"),
          indent: 0,
          quote_kind: None,
          context: None,
          lookup_variables: true,
          local_states: [
            { mode: conf.html, state: @mode.start_state(conf.html), },
          ],
        }
        st
      },
      has_indent=true,
      has_inner_mode=true,
      electric_input=re(
        "^\\s*\\{(\\/|\\/template|\\/deltemplate|\\/switch|fallbackmsg|elseif|else|case|default|ifempty|\\/literal\\})$",
      ),
      line_comment="//",
      block_comment_start="/*",
      block_comment_end="*/",
      block_comment_continue=" * ",
      props={ "useInnerComments": false, "fold": "indent" },
    )
  })
  @mode.register_helper("wordChars", "soy", re("[\\w$]").to_jsval())
  let hint = @js.JsVal::array()
  for t in tag_list {
    hint.push(@js.JsVal::from_string(t.0))
  }
  hint.push(@js.JsVal::from_string("css"))
  hint.push(@js.JsVal::from_string("debugger"))
  @mode.register_helper("hintWords", "soy", hint)
  @mode.define_mime("text/x-soy", @mode.ModeSpec::new("soy"))
}

///|
fn init {
  register()
}
