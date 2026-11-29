// Erlang mode (port of mode/erlang/erlang.js).

///|
using @js {type RegExp}

///|
let type_words : Array[String] = ["-type", "-spec", "-export_type", "-opaque"]

///|
let keyword_words : Array[String] = [
  "after", "begin", "catch", "case", "cond", "end", "fun", "if", "let", "of", "query",
  "receive", "try", "when",
]

///|
let separator_re : RegExp = RegExp::new("[\\->,;]")

///|
let separator_words : Array[String] = ["->", ";", ","]

///|
let operator_atom_words : Array[String] = [
  "and", "andalso", "band", "bnot", "bor", "bsl", "bsr", "bxor", "div", "not", "or",
  "orelse", "rem", "xor",
]

///|
let operator_symbol_re : RegExp = RegExp::new("[\\+\\-\\*\\/<>=\\|:!]")

///|
let operator_symbol_words : Array[String] = [
  "=", "+", "-", "*", "/", ">", ">=", "<", "=<", "=:=", "==", "=/=", "/=", "||",
  "<-", "!",
]

///|
let open_paren_re : RegExp = RegExp::new("[<\\(\\[\\{]")

///|
let open_paren_words : Array[String] = ["<<", "(", "[", "{"]

///|
let close_paren_re : RegExp = RegExp::new("[>\\)\\]\\}]")

///|
let close_paren_words : Array[String] = ["}", "]", ")", ">>"]

///|
let guard_words : Array[String] = [
  "is_atom", "is_binary", "is_bitstring", "is_boolean", "is_float", "is_function",
  "is_integer", "is_list", "is_number", "is_pid", "is_port", "is_record", "is_reference",
  "is_tuple", "atom", "binary", "bitstring", "boolean", "function", "integer", "list",
  "number", "pid", "port", "record", "reference", "tuple",
]

///|
let bif_words : Array[String] = [
  "abs", "adler32", "adler32_combine", "alive", "apply", "atom_to_binary", "atom_to_list",
  "binary_to_atom", "binary_to_existing_atom", "binary_to_list", "binary_to_term",
  "bit_size", "bitstring_to_list", "byte_size", "check_process_code", "contact_binary",
  "crc32", "crc32_combine", "date", "decode_packet", "delete_module", "disconnect_node",
  "element", "erase", "exit", "float", "float_to_list", "garbage_collect", "get",
  "get_keys", "group_leader", "halt", "hd", "integer_to_list", "internal_bif", "iolist_size",
  "iolist_to_binary", "is_alive", "is_atom", "is_binary", "is_bitstring", "is_boolean",
  "is_float", "is_function", "is_integer", "is_list", "is_number", "is_pid", "is_port",
  "is_process_alive", "is_record", "is_reference", "is_tuple", "length", "link",
  "list_to_atom", "list_to_binary", "list_to_bitstring", "list_to_existing_atom",
  "list_to_float", "list_to_integer", "list_to_pid", "list_to_tuple", "load_module",
  "make_ref", "module_loaded", "monitor_node", "node", "node_link", "node_unlink",
  "nodes", "notalive", "now", "open_port", "pid_to_list", "port_close", "port_command",
  "port_connect", "port_control", "pre_loaded", "process_flag", "process_info", "processes",
  "purge_module", "put", "register", "registered", "round", "self", "setelement",
  "size", "spawn", "spawn_link", "spawn_monitor", "spawn_opt", "split_binary", "statistics",
  "term_to_binary", "time", "throw", "tl", "trunc", "tuple_size", "tuple_to_list",
  "unlink", "unregister", "whereis",
]

// upper case: [A-Z] [Ø-Þ] [À-Ö]
// lower case: [a-z] [ß-ö] [ø-ÿ]

///|
let anum_re : RegExp = RegExp::new(
  "[\\w@\\u00d8-\\u00de\\u00c0-\\u00d6\\u00df-\\u00f6\\u00f8-\\u00ff]",
)

///|
let escapes_re : RegExp = RegExp::new(
  "[0-7]{1,3}|[bdefnrstv\\\\\"']|\\^[a-zA-Z]|x[0-9a-zA-Z]{2}|x{[0-9a-zA-Z]+}",
)

///|
let attribute_re : RegExp = RegExp::new(
  "-\\s*[a-z\\u00df-\\u00f6\\u00f8-\\u00ff][\\w\\u00d8-\\u00de\\u00c0-\\u00d6\\u00df-\\u00f6\\u00f8-\\u00ff]*",
)

///|
let fun_arity_re : RegExp = RegExp::new("\\s*\\/\\s*[0-9]")

///|
let call_re : RegExp = RegExp::new("\\s*\\(")

///|
let colon_re : RegExp = RegExp::new("\\s*:")

///|
let variable_start_re : RegExp = RegExp::new(
  "[A-Z_\\u00d8-\\u00de\\u00c0-\\u00d6]",
)

///|
let atom_start_re : RegExp = RegExp::new("[a-z_\\u00df-\\u00f6\\u00f8-\\u00ff]")

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let radix_re : RegExp = RegExp::new("[0-9a-zA-Z]")

///|
let exp_re : RegExp = RegExp::new("[eE]")

///|
let sign_re : RegExp = RegExp::new("[-+]")

///|
let lookahead_re : RegExp = RegExp::new("^\\s*([^\\s%])")

///|
let word_after_re : RegExp = RegExp::new(",|[a-z]+|\\}|\\]|\\)|>>|\\|+|\\(")

///|
priv struct Tok {
  token : String
  column : Int32
  indent : Int32
  type_ : String?
}

///|
priv struct ErlState {
  indent_unit : Int32
  mut token_stack : Array[Tok]
  mut in_string : Bool
  mut in_atom : Bool
}

///|
fn is_member(element : String, list : Array[String]) -> Bool {
  list.contains(element)
}

///|
fn is_member_opt(element : String?, list : Array[String]) -> Bool {
  match element {
    Some(e) => list.contains(e)
    None => false
  }
}

///|
fn peek_token(state : ErlState, depth : Int32) -> Tok? {
  let len = state.token_stack.length()
  if len < depth {
    None
  } else {
    Some(state.token_stack[len - depth])
  }
}

///|
fn peek_token_str(state : ErlState, depth : Int32) -> String? {
  match peek_token(state, depth) {
    Some(t) => Some(t.token)
    None => None
  }
}

///|
fn rval(
  state : ErlState,
  stream : @mode.StringStream,
  type_ : String?,
) -> String? {
  // parse stack
  push_token(state, {
    token: stream.current(),
    column: stream.column(),
    indent: stream.indentation(),
    type_,
  })
  // map erlang token type to CodeMirror style class
  match type_ {
    Some("atom") => Some("atom")
    Some("attribute") => Some("attribute")
    Some("boolean") => Some("atom")
    Some("builtin") => Some("builtin")
    Some("comment") => Some("comment")
    Some("error") => Some("error")
    Some("fun") => Some("meta")
    Some("function") => Some("tag")
    Some("guard") => Some("property")
    Some("keyword") => Some("keyword")
    Some("macro") => Some("variable-2")
    Some("number") => Some("number")
    Some("operator") => Some("operator")
    Some("record") => Some("bracket")
    Some("string") => Some("string")
    Some("type") => Some("def")
    Some("variable") => Some("variable")
    _ => None
  }
}

///|
fn r(state : ErlState, stream : @mode.StringStream, type_ : String) -> String? {
  rval(state, stream, Some(type_))
}

///|
fn push_token(state : ErlState, token : Tok) -> Unit {
  if !(token.type_ == Some("comment") || token.type_ == Some("whitespace")) {
    maybe_drop_pre(state.token_stack, token)
    state.token_stack = maybe_drop_post(state.token_stack)
  }
}

///|
fn maybe_drop_pre(s : Array[Tok], token : Tok) -> Unit {
  let last = s.length() - 1
  if 0 < last && s[last].type_ == Some("record") && token.type_ == Some("dot") {
    ignore(s.pop())
  } else if 0 < last && s[last].type_ == Some("group") {
    ignore(s.pop())
    s.push(token)
  } else {
    s.push(token)
  }
}

///|
fn maybe_drop_post(s : Array[Tok]) -> Array[Tok] {
  if s.length() == 0 {
    return s
  }
  let last = s.length() - 1
  if s[last].type_ == Some("dot") {
    return []
  }
  if last > 1 && s[last].type_ == Some("fun") && s[last - 1].token == "fun" {
    return s[0:last - 1].to_owned()
  }
  match s[last].token {
    "}" => d(s, [("g", ["{"])])
    "]" => d(s, [("i", ["["])])
    ")" => d(s, [("i", ["("])])
    ">>" => d(s, [("i", ["<<"])])
    "end" => d(s, [("i", ["begin", "case", "fun", "if", "receive", "try"])])
    "," =>
      d(s, [("e", ["begin", "try", "when", "->", ",", "(", "[", "{", "<<"])])
    "->" => d(s, [("r", ["when"]), ("m", ["try", "if", "case", "receive"])])
    ";" => d(s, [("E", ["case", "fun", "if", "receive", "try", "when"])])
    "catch" => d(s, [("e", ["try"])])
    "of" => d(s, [("e", ["case"])])
    "after" => d(s, [("e", ["receive", "try"])])
    _ => s
  }
}

///|
/// Descends the stack looking for a token in the given lists, truncating it
/// according to the list's type (see the original for the semantics).
fn d(stack : Array[Tok], tt : Array[(String, Array[String])]) -> Array[Tok] {
  let mut last_type = ""
  for entry in tt {
    let (type_, tokens) = entry
    last_type = type_
    let len = stack.length() - 1
    for i = len - 1; -1 < i; i = i - 1 {
      if is_member(stack[i].token, tokens) {
        let ss = stack[0:i].to_owned()
        match type_ {
          "m" => {
            ss.push(stack[i])
            ss.push(stack[len])
            return ss
          }
          "r" => {
            ss.push(stack[len])
            return ss
          }
          "i" => return ss
          "g" => {
            ss.push({
              token: "group",
              column: 0,
              indent: 0,
              type_: Some("group"),
            })
            return ss
          }
          _ => {
            ss.push(stack[i])
            return ss
          }
        }
      }
    }
  }
  if last_type == "E" {
    []
  } else {
    stack
  }
}

///|
fn nongreedy(
  stream : @mode.StringStream,
  re : RegExp,
  words : Array[String],
) -> Bool {
  if stream.current().length() == 1 && re.matches(stream.current()) {
    stream.back_up(1)
    while stream.peek() is Some(c) && re.matches(c) {
      ignore(stream.next())
      if is_member(stream.current(), words) {
        return true
      }
    }
    stream.back_up(stream.current().length() - 1)
  }
  false
}

///|
fn greedy(
  stream : @mode.StringStream,
  re : RegExp,
  words : Array[String],
) -> Bool {
  if stream.current().length() == 1 && re.matches(stream.current()) {
    while stream.peek() is Some(c) && re.matches(c) {
      ignore(stream.next())
    }
    while 0 < stream.current().length() {
      if is_member(stream.current(), words) {
        return true
      } else {
        stream.back_up(1)
      }
    }
    ignore(stream.next())
  }
  false
}

///|
fn quote(
  stream : @mode.StringStream,
  quote_char : String,
  escape_char : String,
) -> Bool {
  while !stream.eol() {
    let ch = stream.next().unwrap_or("")
    if ch == quote_char {
      return true
    } else if ch == escape_char {
      ignore(stream.next())
    }
  }
  false
}

///|
fn lookahead(stream : @mode.StringStream) -> String {
  match stream.match_re(lookahead_re, consume=false) {
    Some(m) => m.group(1).unwrap_or("")
    None => ""
  }
}

///|
fn tokenizer(stream : @mode.StringStream, state : ErlState) -> String? {
  // in multi-line string
  if state.in_string {
    state.in_string = !quote(stream, "\"", "\\")
    return r(state, stream, "string")
  }
  // in multi-line atom
  if state.in_atom {
    state.in_atom = !quote(stream, "'", "\\")
    return r(state, stream, "atom")
  }
  // whitespace
  if stream.eat_space() {
    return r(state, stream, "whitespace")
  }
  // attributes and type specs
  if peek_token(state, 1) is None && stream.matches(attribute_re) {
    if is_member(stream.current(), type_words) {
      return r(state, stream, "type")
    } else {
      return r(state, stream, "attribute")
    }
  }
  let ch = stream.next().unwrap_or("")
  // comment
  if ch == "%" {
    stream.skip_to_end()
    return r(state, stream, "comment")
  }
  // colon
  if ch == ":" {
    return r(state, stream, "colon")
  }
  // macro
  if ch == "?" {
    ignore(stream.eat_space())
    ignore(stream.eat_while_re(anum_re))
    return r(state, stream, "macro")
  }
  // record
  if ch == "#" {
    ignore(stream.eat_space())
    ignore(stream.eat_while_re(anum_re))
    return r(state, stream, "record")
  }
  // dollar escape
  if ch == "$" {
    if stream.next() == Some("\\") && !stream.matches(escapes_re) {
      return r(state, stream, "error")
    }
    return r(state, stream, "number")
  }
  // dot
  if ch == "." {
    return r(state, stream, "dot")
  }
  // quoted atom
  if ch == "'" {
    state.in_atom = !quote(stream, "'", "\\")
    if !state.in_atom {
      if stream.matches(fun_arity_re, consume=false) {
        ignore(stream.matches(fun_arity_re))
        return r(state, stream, "fun") // 'f'/0 style fun
      }
      if stream.matches(call_re, consume=false) ||
        stream.matches(colon_re, consume=false) {
        return r(state, stream, "function")
      }
    }
    return r(state, stream, "atom")
  }
  // string
  if ch == "\"" {
    state.in_string = !quote(stream, "\"", "\\")
    return r(state, stream, "string")
  }
  // variable
  if variable_start_re.matches(ch) {
    ignore(stream.eat_while_re(anum_re))
    return r(state, stream, "variable")
  }
  // atom/keyword/BIF/function
  if atom_start_re.matches(ch) {
    ignore(stream.eat_while_re(anum_re))
    if stream.matches(fun_arity_re, consume=false) {
      ignore(stream.matches(fun_arity_re))
      return r(state, stream, "fun") // f/0 style fun
    }
    let w = stream.current()
    if is_member(w, keyword_words) {
      return r(state, stream, "keyword")
    } else if is_member(w, operator_atom_words) {
      return r(state, stream, "operator")
    } else if stream.matches(call_re, consume=false) {
      // 'put' and 'erlang:put' are bifs, 'foo:put' is not
      if is_member(w, bif_words) &&
        (
          peek_token_str(state, 1) != Some(":") ||
          peek_token_str(state, 2) == Some("erlang")
        ) {
        return r(state, stream, "builtin")
      } else if is_member(w, guard_words) {
        return r(state, stream, "guard")
      } else {
        return r(state, stream, "function")
      }
    } else if lookahead(stream) == ":" {
      if w == "erlang" {
        return r(state, stream, "builtin")
      } else {
        return r(state, stream, "function")
      }
    } else if is_member(w, ["true", "false"]) {
      return r(state, stream, "boolean")
    } else {
      return r(state, stream, "atom")
    }
  }
  // number
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(digit_re))
    if stream.eat("#") is Some(_) { // 36#aZ  style integer
      if !stream.eat_while_re(radix_re) {
        stream.back_up(1) // "36#" - syntax error
      }
    } else if stream.eat(".") is Some(_) { // float
      if !stream.eat_while_re(digit_re) {
        stream.back_up(1) // "3." - probably end of function
      } else if stream.eat_re(exp_re) is Some(_) { // float with exponent
        if stream.eat_re(sign_re) is Some(_) {
          if !stream.eat_while_re(digit_re) {
            stream.back_up(2) // "2e-" - syntax error
          }
        } else if !stream.eat_while_re(digit_re) {
          stream.back_up(1) // "2e" - syntax error
        }
      }
    }
    return r(state, stream, "number") // normal integer
  }
  // open parens
  if nongreedy(stream, open_paren_re, open_paren_words) {
    return r(state, stream, "open_paren")
  }
  // close parens
  if nongreedy(stream, close_paren_re, close_paren_words) {
    return r(state, stream, "close_paren")
  }
  // separators
  if greedy(stream, separator_re, separator_words) {
    return r(state, stream, "separator")
  }
  // operators
  if greedy(stream, operator_symbol_re, operator_symbol_words) {
    return r(state, stream, "operator")
  }
  rval(state, stream, None)
}

///|
fn word_after(s : String) -> String {
  match word_after_re.match_str(s) {
    Some(m) if m.index == 0 => m.text()
    _ => ""
  }
}

///|
fn get_token_index(
  objs : Array[Tok],
  by_type : Bool,
  propvals : Array[String],
) -> Int32? {
  for i = objs.length() - 1; -1 < i; i = i - 1 {
    let v = if by_type { objs[i].type_ } else { Some(objs[i].token) }
    if is_member_opt(v, propvals) {
      return Some(i)
    }
  }
  None
}

///|
fn get_token(state : ErlState, tokens : Array[String]) -> Tok? {
  let objs = state.token_stack
  match get_token_index(objs, false, tokens) {
    Some(i) => Some(objs[i])
    None => None
  }
}

///|
fn postcomma_token(state : ErlState) -> Tok? {
  let n = state.token_stack.length()
  let objs = state.token_stack[0:if n > 0 { n - 1 } else { 0 }].to_owned()
  match get_token_index(objs, true, ["open_paren"]) {
    Some(i) => Some(objs[i])
    None => None
  }
}

///|
fn default_token(state : ErlState) -> Tok? {
  let objs = state.token_stack
  let stop = get_token_index(objs, true, ["open_paren", "separator", "keyword"])
  let oper = get_token_index(objs, true, ["operator"])
  match (stop, oper) {
    (Some(stop), Some(oper)) if stop < oper => Some(objs[stop + 1])
    (Some(stop), _) => Some(objs[stop])
    _ => None
  }
}

///|
fn indenter(state : ErlState, text_after : String) -> Int32? {
  let unit = state.indent_unit
  let word_after = word_after(text_after)
  if state.in_string || state.in_atom {
    return None
  }
  guard peek_token(state, 2) is Some(prev_t) else { return Some(0) }
  let curr_t = peek_token(state, 1).unwrap()
  if curr_t.token == "when" {
    Some(curr_t.column + unit)
  } else if word_after == "when" && prev_t.type_ == Some("function") {
    Some(prev_t.indent + unit)
  } else if word_after == "(" && curr_t.token == "fun" {
    Some(curr_t.column + 3)
  } else if word_after == "catch" && get_token(state, ["try"]) is Some(t) {
    Some(t.column)
  } else if is_member(word_after, ["end", "after", "of"]) {
    match get_token(state, ["begin", "case", "fun", "if", "receive", "try"]) {
      Some(t) => Some(t.column)
      None => None
    }
  } else if is_member(word_after, close_paren_words) {
    match get_token(state, open_paren_words) {
      Some(t) => Some(t.column)
      None => None
    }
  } else if is_member(curr_t.token, [",", "|", "||"]) ||
    is_member(word_after, [",", "|", "||"]) {
    match postcomma_token(state) {
      Some(t) => Some(t.column + t.token.length())
      None => Some(unit)
    }
  } else if curr_t.token == "->" {
    if is_member(prev_t.token, ["receive", "case", "if", "try"]) {
      Some(prev_t.column + unit + unit)
    } else {
      Some(prev_t.column + unit)
    }
  } else if is_member(curr_t.token, open_paren_words) {
    Some(curr_t.column + curr_t.token.length())
  } else {
    match default_token(state) {
      Some(t) => Some(t.column + unit)
      None => Some(0)
    }
  }
}

///|
impl @mode.ModeState for ErlState with fn copy(self) {
  { ..self, token_stack: self.token_stack.copy(), }
}

///|
impl @mode.ModeState for ErlState with fn token(self, stream) {
  tokenizer(stream, self)
}

///|
impl @mode.ModeState for ErlState with fn indent(self, text_after, _line) {
  indenter(self, text_after)
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/x-erlang", @mode.ModeSpec::new("erlang"))
  @mode.define_mode("erlang", (config, _) => {
    @mode.Mode::new(
      "erlang",
      _ => {
        let st : ErlState = {
          indent_unit: config.indent_unit,
          token_stack: [],
          in_string: false,
          in_atom: false,
        }
        st
      },
      has_indent=true,
      line_comment="%",
    )
  })
}

///|
fn init {
  register()
}
