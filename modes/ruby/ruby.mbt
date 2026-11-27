// Ruby mode (port of mode/ruby/ruby.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
let keyword_list : Array[String] = [
  "alias", "and", "BEGIN", "begin", "break", "case", "class", "def", "defined?",
  "do", "else", "elsif", "END", "end", "ensure", "false", "for", "if", "in", "module",
  "next", "not", "or", "redo", "rescue", "retry", "return", "self", "super", "then",
  "true", "undef", "unless", "until", "when", "while", "yield", "nil", "raise", "throw",
  "catch", "fail", "loop", "callcc", "caller", "lambda", "proc", "public", "protected",
  "private", "require", "load", "require_relative", "extend", "autoload", "__END__",
  "__FILE__", "__LINE__", "__dir__",
]

///|
let indent_words : Array[String] = [
  "def", "class", "case", "for", "while", "until", "module", "catch", "loop", "proc",
  "begin",
]

///|
let dedent_words : Array[String] = ["end", "until"]

///|
fn opening(c : String) -> String? {
  match c {
    "[" => Some("]")
    "{" => Some("}")
    "(" => Some(")")
    _ => None
  }
}

///|
fn closing(c : String) -> String? {
  match c {
    "]" => Some("[")
    "}" => Some("{")
    ")" => Some("(")
    _ => None
  }
}

///|
priv struct Ctx {
  prev : Ctx?
  type_ : String
  indented : Int32
}

///|
priv enum Tok {
  Base
  BaseUntilBrace(Int32)
  /// The flag is shared between copies of the state, as the original's
  /// closure variable is.
  BaseOnce(Ref[Bool])
  Quoted(String, String, Bool, Bool)
  HereDoc(String, Bool)
  BlockComment
}

///|
priv struct RubyState {
  conf : Conf
  tokenize : Array[Tok]
  mut indented : Int32
  mut context : Ctx
  mut continued_line : Bool
  mut last_tok : String?
  mut var_list : Bool
}

///|
priv struct Conf {
  indent_unit : Int32
  mut cur_punc : String?
}

///|
fn chain(tok : Tok, stream : @mode.StringStream, state : RubyState) -> String? {
  state.tokenize.push(tok)
  run_tok(tok, stream, state)
}

///|
fn run_tok(
  tok : Tok,
  stream : @mode.StringStream,
  state : RubyState,
) -> String? {
  match tok {
    Base => token_base(stream, state)
    BaseUntilBrace(depth) => token_base_until_brace(depth, stream, state)
    BaseOnce(called) =>
      if called.val {
        ignore(state.tokenize.pop())
        run_tok(top(state), stream, state)
      } else {
        called.val = true
        token_base(stream, state)
      }
    Quoted(quote, style, embed, unescaped) =>
      read_quoted(quote, style, embed, unescaped, stream, state)
    HereDoc(phrase, may_indent) => {
      if may_indent {
        ignore(stream.eat_space())
      }
      if stream.match_str(phrase) {
        ignore(state.tokenize.pop())
      } else {
        stream.skip_to_end()
      }
      Some("string")
    }
    BlockComment => {
      if stream.sol() && stream.match_str("=end") && stream.eol() {
        ignore(state.tokenize.pop())
      }
      stream.skip_to_end()
      Some("comment")
    }
  }
}

///|
fn top(state : RubyState) -> Tok {
  state.tokenize[state.tokenize.length() - 1]
}

///|
let wq_re : RegExp = re("[WQ]")

///|
let r_re : RegExp = re("[r]")

///|
let wxq_re : RegExp = re("[wxq]")

///|
let delim_re : RegExp = re("[^\\w\\s=]")

///|
let heredoc_re : RegExp = re(
  "^<([-~])[\\`\\\"\\']?([a-zA-Z_?]\\w*)[\\`\\\"\\']?(?:;|$)",
)

///|
let hex_re : RegExp = re("[\\da-fA-F]")

///|
let bin_re : RegExp = re("[01]")

///|
let oct_re : RegExp = re("[0-7]")

///|
let digit_re : RegExp = re("\\d")

///|
let number_re : RegExp = re("^[\\d_]*(?:\\.[\\d_]+)?(?:[eE][+\\-]?[\\d_]+)?")

///|
let ctrl_meta_re : RegExp = re("^\\\\[CM]-")

///|
let word_re : RegExp = re("\\w")

///|
let angle_re : RegExp = re("[\\<\\>]")

///|
let op_symbol_re : RegExp = re("[\\+\\-\\*\\/\\&\\|\\:\\!]")

///|
let symbol_start_re : RegExp = re("[a-zA-Z$@_\\xa1-\\uffff]")

///|
let symbol_char_re : RegExp = re("[\\w$\\xa1-\\uffff]")

///|
let symbol_end_re : RegExp = re("[\\?\\!\\=]")

///|
let ivar_re : RegExp = re("^@?[a-zA-Z_\\xa1-\\uffff]")

///|
let word_uni_re : RegExp = re("[\\w\\xa1-\\uffff]")

///|
let gvar_start_re : RegExp = re("[a-zA-Z_]")

///|
let ident_start_re : RegExp = re("[a-zA-Z_\\xa1-\\uffff]")

///|
let qmark_bang_re : RegExp = re("[\\?\\!]")

///|
let punc_re : RegExp = re("[\\(\\)\\[\\]{}\\\\;]")

///|
let operator_re : RegExp = re("[=+\\-\\/*:\\.^%<>~|]")

///|
fn token_base(stream : @mode.StringStream, state : RubyState) -> String? {
  if stream.sol() && stream.match_str("=begin") && stream.eol() {
    state.tokenize.push(BlockComment)
    return Some("comment")
  }
  if stream.eat_space() {
    return None
  }
  let ch = stream.next().unwrap_or("")
  if ch == "`" || ch == "'" || ch == "\"" {
    chain(Quoted(ch, "string", ch == "\"" || ch == "`", false), stream, state)
  } else if ch == "/" {
    if regexp_ahead(stream) {
      chain(Quoted(ch, "string-2", true, false), stream, state)
    } else {
      Some("operator")
    }
  } else if ch == "%" {
    let mut style = "string"
    let mut embed = true
    if stream.eat("s") is Some(_) {
      style = "atom"
    } else if stream.eat_re(wq_re) is Some(_) {
      style = "string"
    } else if stream.eat_re(r_re) is Some(_) {
      style = "string-2"
    } else if stream.eat_re(wxq_re) is Some(_) {
      style = "string"
      embed = false
    }
    match stream.eat_re(delim_re) {
      None => Some("operator")
      Some(d) => {
        let delim = opening(d).unwrap_or(d)
        chain(Quoted(delim, style, embed, true), stream, state)
      }
    }
  } else if ch == "#" {
    stream.skip_to_end()
    Some("comment")
  } else if ch == "<" && stream.match_re(heredoc_re) is Some(m) {
    chain(
      HereDoc(m.group(2).unwrap_or(""), m.group(1) is Some(s) && s != ""),
      stream,
      state,
    )
  } else if ch == "0" {
    if stream.eat("x") is Some(_) {
      ignore(stream.eat_while_re(hex_re))
    } else if stream.eat("b") is Some(_) {
      ignore(stream.eat_while_re(bin_re))
    } else {
      ignore(stream.eat_while_re(oct_re))
    }
    Some("number")
  } else if digit_re.matches(ch) {
    ignore(stream.match_re(number_re))
    Some("number")
  } else if ch == "?" {
    while stream.matches(ctrl_meta_re) {

    }
    if stream.eat("\\") is Some(_) {
      ignore(stream.eat_while_re(word_re))
    } else {
      ignore(stream.next())
    }
    Some("string")
  } else if ch == ":" {
    if stream.eat("'") is Some(_) {
      return chain(Quoted("'", "atom", false, false), stream, state)
    }
    if stream.eat("\"") is Some(_) {
      return chain(Quoted("\"", "atom", true, false), stream, state)
    }
    // :> :>> :< :<< are valid symbols
    if stream.eat_re(angle_re) is Some(_) {
      ignore(stream.eat_re(angle_re))
      return Some("atom")
    }
    // :+ :- :/ :* :| :& :! are valid symbols
    if stream.eat_re(op_symbol_re) is Some(_) {
      return Some("atom")
    }
    // Symbols can't start by a digit
    if stream.eat_re(symbol_start_re) is Some(_) {
      ignore(stream.eat_while_re(symbol_char_re))
      // Only one ? ! = is allowed and only as the last character
      ignore(stream.eat_re(symbol_end_re))
      return Some("atom")
    }
    Some("operator")
  } else if ch == "@" && stream.matches(ivar_re) {
    ignore(stream.eat("@"))
    ignore(stream.eat_while_re(word_uni_re))
    Some("variable-2")
  } else if ch == "$" {
    if stream.eat_re(gvar_start_re) is Some(_) {
      ignore(stream.eat_while_re(word_re))
    } else if stream.eat_re(digit_re) is Some(_) {
      ignore(stream.eat_re(digit_re))
    } else {
      ignore(stream.next()) // Must be a special global like $: or $!
    }
    Some("variable-3")
  } else if ident_start_re.matches(ch) {
    ignore(stream.eat_while_re(word_uni_re))
    ignore(stream.eat_re(qmark_bang_re))
    if stream.eat(":") is Some(_) {
      return Some("atom")
    }
    Some("ident")
  } else if ch == "|" &&
    (
      state.var_list ||
      state.last_tok == Some("{") ||
      state.last_tok == Some("do")
    ) {
    state.conf.cur_punc = Some("|")
    None
  } else if punc_re.matches(ch) {
    state.conf.cur_punc = Some(ch)
    None
  } else if ch == "-" && stream.eat(">") is Some(_) {
    Some("arrow")
  } else if operator_re.matches(ch) {
    let more = stream.eat_while_re(operator_re)
    if ch == "." && !more {
      state.conf.cur_punc = Some(".")
    }
    Some("operator")
  } else {
    None
  }
}

///|
fn regexp_ahead(stream : @mode.StringStream) -> Bool {
  let start = stream.pos
  let mut depth = 0
  let mut found = false
  let mut escaped = false
  while stream.next() is Some(next) {
    if !escaped {
      if next == "[" || next == "{" || next == "(" {
        depth += 1
      } else if next == "]" || next == "}" || next == ")" {
        depth -= 1
        if depth < 0 {
          break
        }
      } else if next == "/" && depth == 0 {
        found = true
        break
      }
      escaped = next == "\\"
    } else {
      escaped = false
    }
  }
  stream.back_up(stream.pos - start)
  found
}

///|
fn token_base_until_brace(
  depth : Int32,
  stream : @mode.StringStream,
  state : RubyState,
) -> String? {
  if stream.peek() == Some("}") {
    if depth == 1 {
      ignore(state.tokenize.pop())
      return run_tok(top(state), stream, state)
    } else {
      state.tokenize[state.tokenize.length() - 1] = BaseUntilBrace(depth - 1)
    }
  } else if stream.peek() == Some("{") {
    state.tokenize[state.tokenize.length() - 1] = BaseUntilBrace(depth + 1)
  }
  token_base(stream, state)
}

///|
let at_dollar_re : RegExp = re("[@\\$]")

///|
fn read_quoted(
  quote : String,
  style : String,
  embed : Bool,
  unescaped : Bool,
  stream : @mode.StringStream,
  state : RubyState,
) -> String? {
  let mut escaped = false
  if state.context.type_ == "read-quoted-paused" {
    state.context = state.context.prev.unwrap()
    ignore(stream.eat("}"))
  }
  while stream.next() is Some(ch) {
    if ch == quote && (unescaped || !escaped) {
      ignore(state.tokenize.pop())
      break
    }
    if embed && ch == "#" && !escaped {
      if stream.eat("{") is Some(_) {
        if quote == "}" {
          state.context = {
            prev: Some(state.context),
            type_: "read-quoted-paused",
            indented: 0,
          }
        }
        state.tokenize.push(BaseUntilBrace(1))
        break
      } else if at_dollar_re.matches(stream.peek().unwrap_or("")) {
        state.tokenize.push(BaseOnce({ val: false, }))
        break
      }
    }
    escaped = !escaped && ch == "\\"
  }
  Some(style)
}

///|
let upper_start_re : RegExp = re("^[A-Z]")

///|
let open_re : RegExp = re("[\\(\\[\\{]")

///|
let close_re : RegExp = re("[\\)\\]\\}]")

///|
impl @mode.ModeState for RubyState with fn copy(self) {
  { ..self, tokenize: self.tokenize.copy(), }
}

///|
impl @mode.ModeState for RubyState with fn token(self, stream) {
  let state = self
  state.conf.cur_punc = None
  if stream.sol() {
    state.indented = stream.indentation()
  }
  let mut style = run_tok(top(state), stream, state)
  let cur_punc = state.conf.cur_punc
  let mut this_tok = cur_punc
  let mut kwtype = ""
  if style == Some("ident") {
    let word = stream.current()
    style = Some(
      if state.last_tok == Some(".") {
        "property"
      } else if keyword_list.contains(word) {
        "keyword"
      } else if upper_start_re.matches(word) {
        "tag"
      } else if state.last_tok == Some("def") ||
        state.last_tok == Some("class") ||
        state.var_list {
        "def"
      } else {
        "variable"
      },
    )
    if style == Some("keyword") {
      this_tok = Some(word)
      if indent_words.contains(word) {
        kwtype = "indent"
      } else if dedent_words.contains(word) {
        kwtype = "dedent"
      } else if (word == "if" || word == "unless") &&
        stream.column() == stream.indentation() {
        kwtype = "indent"
      } else if word == "do" && state.context.indented < state.indented {
        kwtype = "indent"
      }
    }
  }
  if cur_punc is Some(_) || (style is Some(s) && s != "comment") {
    state.last_tok = this_tok
  }
  if cur_punc == Some("|") {
    state.var_list = !state.var_list
  }
  let punc = cur_punc.unwrap_or("null")
  if kwtype == "indent" || open_re.matches(punc) {
    state.context = {
      prev: Some(state.context),
      type_: match cur_punc {
        Some(p) => p
        None => style.unwrap_or("null")
      },
      indented: state.indented,
    }
  } else if (kwtype == "dedent" || close_re.matches(punc)) &&
    state.context.prev is Some(prev) {
    state.context = prev
  }
  if stream.eol() {
    state.continued_line = cur_punc == Some("\\") || style == Some("operator")
  }
  style
}

///|
let closed_kw_re : RegExp = re("^(?:end|until|else|elsif|when|rescue)\\b")

///|
impl @mode.ModeState for RubyState with fn indent(self, text_after, _line) {
  if !(top(self) is Base) {
    return None
  }
  let indent_unit = self.conf.indent_unit
  let first_char = @js.str_char_at(text_after, 0)
  let ct = self.context
  let closed = (closing(first_char) is Some(c) && ct.type_ == c) ||
    (ct.type_ == "keyword" && closed_kw_re.matches(text_after))
  Some(
    ct.indented +
    (if closed { 0 } else { indent_unit }) +
    (if self.continued_line { indent_unit } else { 0 }),
  )
}

///|
impl @mode.ModeState for RubyState with fn get(self, key) {
  match key {
    // Only the depth of the tokenizer stack is observable from outside.
    "tokenize" => Json::array(self.tokenize.map(_ => Json::string("tokenize")))
    "indented" => Json::number(self.indented.to_double())
    "continuedLine" => Json::boolean(self.continued_line)
    "varList" => Json::boolean(self.var_list)
    // Whether `context.prev` is set (read by the slim mode).
    "context.prev" => Json::boolean(self.context.prev is Some(_))
    "lastTok" =>
      match self.last_tok {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn ruby_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let conf : Conf = { indent_unit: config.indent_unit, cur_punc: None, }
  @mode.Mode::new(
    "ruby",
    _ => {
      let st : RubyState = {
        conf,
        tokenize: [Base],
        indented: 0,
        context: { prev: None, type_: "top", indented: -config.indent_unit, },
        continued_line: false,
        last_tok: None,
        var_list: false,
      }
      st
    },
    has_indent=true,
    electric_input=re("^\\s*(?:end|rescue|elsif|else|\\})$"),
    line_comment="#",
    props={ "fold": Json::string("indent") },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ruby", ruby_mode)
  @mode.define_mime("text/x-ruby", @mode.ModeSpec::new("ruby"))
  let hint = @js.JsVal::array()
  for w in keyword_list {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "ruby", hint)
}

///|
fn init {
  register()
}
