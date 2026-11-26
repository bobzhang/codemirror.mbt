// CoffeeScript mode (port of mode/coffeescript/coffeescript.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b")
}

///|
let operators : RegExp = RegExp::new(
  "^(?:->|=>|\\+[+=]?|-[\\-=]?|\\*[\\*=]?|\\/[\\/=]?|[=!]=|<[><]?=?|>>?=?|%=?|&=?|\\|=?|\\^=?|\\~|!|\\?|(or|and|\\|\\||&&|\\?)=)",
)

///|
let delimiters : RegExp = RegExp::new("^(?:[()\\[\\]{},:`=;]|\\.\\.?\\.?)")

///|
let identifiers : RegExp = RegExp::new("^[_A-Za-z$][_A-Za-z$0-9]*")

///|
let at_prop : RegExp = RegExp::new("^@[_A-Za-z$][_A-Za-z$0-9]*")

///|
let word_operators : RegExp = word_regexp([
  "and", "or", "not", "is", "isnt", "in", "instanceof", "typeof",
])

///|
let indent_keyword_list : Array[String] = [
  "for", "while", "loop", "if", "unless", "else", "switch", "try", "catch", "finally",
  "class",
]

///|
let common_keywords : Array[String] = [
  "break", "by", "continue", "debugger", "delete", "do", "in", "of", "new", "return",
  "then", "this", "@", "throw", "when", "until", "extends",
]

///|
let keywords : RegExp = {
  let all = indent_keyword_list.copy()
  all.append(common_keywords)
  word_regexp(all)
}

///|
let indent_keywords : RegExp = word_regexp(indent_keyword_list)

///|
let string_prefixes : RegExp = RegExp::new("^('{3}|\\\"{3}|['\\\"])")

///|
let regex_prefixes : RegExp = RegExp::new("^(\\/{3}|\\/)")

///|
let constants : RegExp = word_regexp([
  "Infinity", "NaN", "undefined", "null", "true", "false", "on", "off", "yes", "no",
])

///|
let number_start_re : RegExp = RegExp::new("^-?[0-9\\.]")

///|
let float_res : Array[RegExp] = [
  RegExp::new("^-?\\d*\\.\\d+(e[\\+\\-]?\\d+)?", flags="i"),
  RegExp::new("^-?\\d+\\.\\d*"),
  RegExp::new("^-?\\.\\d+"),
]

///|
let int_res : Array[RegExp] = [
  RegExp::new("^-?0x[0-9a-f]+", flags="i"),
  RegExp::new("^-?[1-9]\\d*(e[\\+\\-]?\\d+)?"),
  RegExp::new("^-?0(?![\\dx])", flags="i"),
]

///|
let regex_rest_re : RegExp = RegExp::new("^.*\\/")

///|
let string_body_re : RegExp = RegExp::new("[^'\"\\/\\\\]")

///|
let string_quote_re : RegExp = RegExp::new("['\"\\/]")

///|
let not_hash_re : RegExp = RegExp::new("[^#]")

///|
/// Scopes are shared between copies of the state (their alignment is
/// updated in place), as in the original.
priv struct Scope {
  offset : Int32
  type_ : String
  prev : Scope?
  mut align : Bool?
  align_offset : Int32
}

///|
priv enum Tok {
  Base
  /// Delimiter, single line, and the style (shared, as the original's
  /// closure variable, which turns into "error" after an unterminated
  /// single-line string when `singleLineStringErrors` is set).
  Str(String, Bool, Ref[String])
  LongComment
}

///|
priv struct CoffeeState {
  indent_unit : Int32
  single_line_string_errors : Bool
  mut tokenize : Tok
  mut scope : Scope
  mut prop : Bool
  mut dedent : Bool
}

///|
fn indent(
  stream : @mode.StringStream,
  state : CoffeeState,
  type_ : String,
) -> Unit {
  let mut offset = 0
  let mut align : Bool? = Some(false)
  let mut align_offset = 0
  let mut scope = Some(state.scope)
  while scope is Some(s) {
    if s.type_ == "coffee" || s.type_ == "}" {
      offset = s.offset + state.indent_unit
      break
    }
    scope = s.prev
  }
  if type_ != "coffee" {
    align = None
    align_offset = stream.column() + stream.current().length()
  } else if state.scope.align == Some(true) {
    state.scope.align = Some(false)
  }
  state.scope = { offset, type_, prev: Some(state.scope), align, align_offset, }
}

///|
fn dedent(stream : @mode.StringStream, state : CoffeeState) -> Bool {
  guard state.scope.prev is Some(_) else { return false }
  if state.scope.type_ == "coffee" {
    let indent = stream.indentation()
    let mut matched = false
    let mut scope = Some(state.scope)
    while scope is Some(s) {
      if indent == s.offset {
        matched = true
        break
      }
      scope = s.prev
    }
    if !matched {
      return true
    }
    while state.scope.prev is Some(p) && state.scope.offset != indent {
      state.scope = p
    }
    false
  } else {
    state.scope = state.scope.prev.unwrap()
    false
  }
}

///|
fn token_base(stream : @mode.StringStream, state : CoffeeState) -> String? {
  // Handle scope changes
  if stream.sol() {
    if state.scope.align is None {
      state.scope.align = Some(false)
    }
    let scope_offset = state.scope.offset
    if stream.eat_space() {
      let line_offset = stream.indentation()
      if line_offset > scope_offset && state.scope.type_ == "coffee" {
        return Some("indent")
      } else if line_offset < scope_offset {
        return Some("dedent")
      }
      return None
    } else if scope_offset > 0 {
      ignore(dedent(stream, state))
    }
  }
  if stream.eat_space() {
    return None
  }
  let ch = stream.peek()
  // Handle docco title comment (single line)
  if stream.match_str("####") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Handle multi line comments
  if stream.match_str("###") {
    state.tokenize = LongComment
    return run(LongComment, stream, state)
  }
  // Single line comment
  if ch == Some("#") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Handle number literals
  if stream.matches(number_start_re, consume=false) {
    let mut float_literal = false
    for r in float_res {
      if stream.matches(r) {
        float_literal = true
      }
    }
    if float_literal {
      // prevent from getting extra . on 1..
      if stream.peek() == Some(".") {
        stream.back_up(1)
      }
      return Some("number")
    }
    let mut int_literal = false
    for r in int_res {
      if stream.matches(r) {
        int_literal = true
      }
    }
    if int_literal {
      return Some("number")
    }
  }
  // Handle strings
  if stream.matches(string_prefixes) {
    let t = Str(stream.current(), false, { val: "string", })
    state.tokenize = t
    return run(t, stream, state)
  }
  // Handle regex literals
  if stream.matches(regex_prefixes) {
    if stream.current() != "/" || stream.matches(regex_rest_re, consume=false) {
      // prevent highlight of division
      let t = Str(stream.current(), true, { val: "string-2", })
      state.tokenize = t
      return run(t, stream, state)
    } else {
      stream.back_up(1)
    }
  }
  // Handle operators and delimiters
  if stream.matches(operators) || stream.matches(word_operators) {
    return Some("operator")
  }
  if stream.matches(delimiters) {
    return Some("punctuation")
  }
  if stream.matches(constants) {
    return Some("atom")
  }
  if stream.matches(at_prop) || (state.prop && stream.matches(identifiers)) {
    return Some("property")
  }
  if stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  Some("error")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : CoffeeState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Str(delimiter, singleline, outclass) => {
      while !stream.eol() {
        ignore(stream.eat_while_re(string_body_re))
        if stream.eat("\\") is Some(_) {
          ignore(stream.next())
          if singleline && stream.eol() {
            return Some(outclass.val)
          }
        } else if stream.match_str(delimiter) {
          state.tokenize = Base
          return Some(outclass.val)
        } else {
          ignore(stream.eat_re(string_quote_re))
        }
      }
      if singleline {
        if state.single_line_string_errors {
          outclass.val = "error"
        } else {
          state.tokenize = Base
        }
      }
      Some(outclass.val)
    }
    LongComment => {
      while !stream.eol() {
        ignore(stream.eat_while_re(not_hash_re))
        if stream.match_str("###") {
          state.tokenize = Base
          break
        }
        ignore(stream.eat_while("#"))
      }
      Some("comment")
    }
  }
}

///|
fn token_lexer(stream : @mode.StringStream, state : CoffeeState) -> String? {
  let style = run(state.tokenize, stream, state)
  let current = stream.current()
  // Handle scope changes.
  if current == "return" {
    state.dedent = true
  }
  if ((current == "->" || current == "=>") && stream.eol()) ||
    style == Some("indent") {
    indent(stream, state, "coffee")
  }
  let delimiter_index = @js.str_index_of("[({", current, 0)
  if delimiter_index != -1 {
    indent(
      stream,
      state,
      @js.str_slice("])}", delimiter_index, delimiter_index + 1),
    )
  }
  if indent_keywords.matches(current) {
    indent(stream, state, "coffee")
  }
  if current == "then" {
    ignore(dedent(stream, state))
  }
  if style == Some("dedent") {
    if dedent(stream, state) {
      return Some("error")
    }
  }
  if @js.str_index_of("])}", current, 0) != -1 {
    while state.scope.type_ == "coffee" && state.scope.prev is Some(p) {
      state.scope = p
    }
    if state.scope.type_ == current {
      match state.scope.prev {
        Some(p) => state.scope = p
        None => ()
      }
    }
  }
  if state.dedent && stream.eol() {
    if state.scope.type_ == "coffee" && state.scope.prev is Some(p) {
      state.scope = p
    }
    state.dedent = false
  }
  style
}

///|
impl @mode.ModeState for CoffeeState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CoffeeState with fn token(self, stream) {
  let state = self
  let fill_align = if state.scope.align is None {
    Some(state.scope)
  } else {
    None
  }
  match fill_align {
    Some(s) if stream.sol() => s.align = Some(false)
    _ => ()
  }
  let style = token_lexer(stream, state)
  match style {
    Some(s) if s != "" && s != "comment" => {
      match fill_align {
        Some(f) => f.align = Some(true)
        None => ()
      }
      state.prop = s == "punctuation" && stream.current() == "."
    }
    _ => ()
  }
  style
}

///|
impl @mode.ModeState for CoffeeState with fn indent(self, text, _line) {
  if !(self.tokenize is Base) {
    return Some(0)
  }
  let mut scope = self.scope
  let first = @js.str_char_at(text, 0)
  let closer = first != "" && @js.str_index_of("])}", first, 0) > -1
  if closer {
    while scope.type_ == "coffee" && scope.prev is Some(p) {
      scope = p
    }
  }
  let closes = closer && scope.type_ == first
  if scope.align == Some(true) {
    Some(scope.align_offset - (if closes { 1 } else { 0 }))
  } else if closes {
    Some(scope.prev.unwrap_or(scope).offset)
  } else {
    Some(scope.offset)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("coffeescript", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "coffeescript",
      basecolumn => {
        let st : CoffeeState = {
          indent_unit: config.indent_unit,
          single_line_string_errors,
          tokenize: Base,
          scope: {
            offset: basecolumn,
            type_: "coffee",
            prev: None,
            align: Some(false),
            align_offset: 0,
          },
          prop: false,
          dedent: false,
        }
        st
      },
      has_indent=true,
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  for
    mime in [
      "application/vnd.coffeescript", "text/x-coffeescript", "text/coffeescript",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("coffeescript"))
  }
}

///|
fn init {
  register()
}
