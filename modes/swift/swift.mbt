// Swift mode (port of mode/swift/swift.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
let keywords : Array[String] = [
  "_", "var", "let", "actor", "class", "enum", "extension", "import", "protocol",
  "struct", "func", "typealias", "associatedtype", "open", "public", "internal",
  "fileprivate", "private", "deinit", "init", "new", "override", "self", "subscript",
  "super", "convenience", "dynamic", "final", "indirect", "lazy", "required", "static",
  "unowned", "unowned(safe)", "unowned(unsafe)", "weak", "as", "is", "break", "case",
  "continue", "default", "else", "fallthrough", "for", "guard", "if", "in", "repeat",
  "switch", "where", "while", "defer", "return", "inout", "mutating", "nonmutating",
  "isolated", "nonisolated", "catch", "do", "rethrows", "throw", "throws", "async",
  "await", "try", "didSet", "get", "set", "willSet", "assignment", "associativity",
  "infix", "left", "none", "operator", "postfix", "precedence", "precedencegroup",
  "prefix", "right", "Any", "AnyObject", "Type", "dynamicType", "Self", "Protocol",
  "__COLUMN__", "__FILE__", "__FUNCTION__", "__LINE__",
]

///|
let defining_keywords : Array[String] = [
  "var", "let", "actor", "class", "enum", "extension", "import", "protocol", "struct",
  "func", "typealias", "associatedtype", "for",
]

///|
let atoms : Array[String] = ["true", "false", "nil", "self", "super", "_"]

///|
let types : Array[String] = [
  "Array", "Bool", "Character", "Dictionary", "Double", "Float", "Int", "Int8", "Int16",
  "Int32", "Int64", "Never", "Optional", "Set", "String", "UInt8", "UInt16", "UInt32",
  "UInt64", "Void",
]

///|
let operators : String = "+-/*%=|&<>~^?!"

///|
let punc : String = ":;,.(){}[]"

///|
let binary : RegExp = re("^\\-?0b[01][01_]*")

///|
let octal : RegExp = re("^\\-?0o[0-7][0-7_]*")

///|
let hexadecimal : RegExp = re(
  "^\\-?0x[\\dA-Fa-f][\\dA-Fa-f_]*(?:(?:\\.[\\dA-Fa-f][\\dA-Fa-f_]*)?[Pp]\\-?\\d[\\d_]*)?",
)

///|
let decimal : RegExp = re(
  "^\\-?\\d[\\d_]*(?:\\.\\d[\\d_]*)?(?:[Ee]\\-?\\d[\\d_]*)?",
)

///|
let identifier : RegExp = re("^\\$\\d+|(`?)[_A-Za-z][_A-Za-z$0-9]*\\1")

///|
let property : RegExp = re("^\\.(?:\\$\\d+|(`?)[_A-Za-z][_A-Za-z$0-9]*\\1)")

///|
let instruction : RegExp = re("^\\#[A-Za-z]+")

///|
let attribute : RegExp = re("^@(?:\\$\\d+|(`?)[_A-Za-z][_A-Za-z$0-9]*\\1)")

///|
let string_open_re : RegExp = re("(\"\"\"|\"|')")

///|
priv enum Tok {
  Str(String)
  Comment
  /// The paren depth is shared between copies, like the original's closure
  /// variable.
  UntilClosingParen(Ref[Int32])
}

///|
priv struct Ctx {
  prev : Ctx?
  align : Int32?
  indented : Int32
}

///|
priv struct SwiftState {
  indent_unit : Int32
  mut prev : String?
  mut context : Ctx?
  mut indented : Int32
  tokenize : Array[Tok]
}

///|
fn contains_char(s : String, ch : String) -> Bool {
  ch != "" && @js.str_index_of(s, ch, 0) > -1
}

///|
fn token_base(
  stream : @mode.StringStream,
  state : SwiftState,
  prev : String?,
) -> String? {
  if stream.sol() {
    state.indented = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let ch = stream.peek().unwrap_or("")
  if ch == "/" {
    if stream.match_str("//") {
      stream.skip_to_end()
      return Some("comment")
    }
    if stream.match_str("/*") {
      state.tokenize.push(Comment)
      return token_comment(stream, state)
    }
  }
  if stream.matches(instruction) {
    return Some("builtin")
  }
  if stream.matches(attribute) {
    return Some("attribute")
  }
  if stream.matches(binary) ||
    stream.matches(octal) ||
    stream.matches(hexadecimal) ||
    stream.matches(decimal) {
    return Some("number")
  }
  if stream.matches(property) {
    return Some("property")
  }
  if contains_char(operators, ch) {
    ignore(stream.next())
    return Some("operator")
  }
  if contains_char(punc, ch) {
    ignore(stream.next())
    ignore(stream.match_str(".."))
    return Some("punctuation")
  }
  match stream.match_re(string_open_re) {
    Some(m) => {
      let tok = Str(m.text())
      state.tokenize.push(tok)
      return run_tok(tok, stream, state, None)
    }
    None => ()
  }
  if stream.matches(identifier) {
    let ident = stream.current()
    if types.contains(ident) {
      return Some("variable-2")
    }
    if atoms.contains(ident) {
      return Some("atom")
    }
    if keywords.contains(ident) {
      if defining_keywords.contains(ident) {
        state.prev = Some("define")
      }
      return Some("keyword")
    }
    if prev == Some("define") {
      return Some("def")
    }
    return Some("variable")
  }
  ignore(stream.next())
  None
}

///|
fn run_tok(
  tok : Tok,
  stream : @mode.StringStream,
  state : SwiftState,
  prev : String?,
) -> String? {
  match tok {
    Str(q) => token_string(q, stream, state)
    Comment => token_comment(stream, state)
    UntilClosingParen(depth) => {
      let inner = token_base(stream, state, prev)
      if inner == Some("punctuation") {
        if stream.current() == "(" {
          depth.val += 1
        } else if stream.current() == ")" {
          if depth.val == 0 {
            stream.back_up(1)
            ignore(state.tokenize.pop())
            return current_tok(stream, state, None)
          } else {
            depth.val -= 1
          }
        }
      }
      inner
    }
  }
}

///|
fn current_tok(
  stream : @mode.StringStream,
  state : SwiftState,
  prev : String?,
) -> String? {
  match state.tokenize.last() {
    Some(t) => run_tok(t, stream, state, prev)
    None => token_base(stream, state, prev)
  }
}

///|
fn token_string(
  open_quote : String,
  stream : @mode.StringStream,
  state : SwiftState,
) -> String? {
  let single_line = open_quote.length() == 1
  let mut escaped = false
  while stream.peek() is Some(ch) {
    if escaped {
      ignore(stream.next())
      if ch == "(" {
        state.tokenize.push(UntilClosingParen({ val: 0, }))
        return Some("string")
      }
      escaped = false
    } else if stream.match_str(open_quote) {
      ignore(state.tokenize.pop())
      return Some("string")
    } else {
      ignore(stream.next())
      escaped = ch == "\\"
    }
  }
  if single_line {
    ignore(state.tokenize.pop())
  }
  Some("string")
}

///|
fn token_comment(stream : @mode.StringStream, state : SwiftState) -> String? {
  while stream.next() is Some(ch) {
    if ch == "/" && stream.eat("*") is Some(_) {
      state.tokenize.push(Comment)
    } else if ch == "*" && stream.eat("/") is Some(_) {
      ignore(state.tokenize.pop())
      break
    }
  }
  Some("comment")
}

///|
let align_none_re : RegExp = re("^\\s*($|\\/[\\/\\*])")

///|
fn push_context(state : SwiftState, stream : @mode.StringStream) -> Unit {
  let align = if stream.matches(align_none_re, consume=false) {
    None
  } else {
    Some(stream.column() + 1)
  }
  state.context = Some({ prev: state.context, align, indented: state.indented, })
}

///|
fn pop_context(state : SwiftState) -> Unit {
  match state.context {
    Some(c) => {
      state.indented = c.indented
      state.context = c.prev
    }
    None => ()
  }
}

///|
let bracket_re : RegExp = re("[\\(\\[\\{]|([\\]\\)\\}])")

///|
impl @mode.ModeState for SwiftState with fn copy(self) {
  { ..self, tokenize: self.tokenize.copy(), }
}

///|
impl @mode.ModeState for SwiftState with fn token(self, stream) {
  let state = self
  let prev = state.prev
  state.prev = None
  let style = current_tok(stream, state, prev)
  match style {
    None | Some("comment") | Some("") => state.prev = prev
    Some(s) => if state.prev is None { state.prev = Some(s) }
  }
  if style == Some("punctuation") {
    match bracket_re.exec(stream.current()) {
      Some(m) =>
        if m.group(1) is Some(_) {
          pop_context(state)
        } else {
          push_context(state, stream)
        }
      None => ()
    }
  }
  style
}

///|
let closing_re : RegExp = re("^[\\]\\}\\)]")

///|
impl @mode.ModeState for SwiftState with fn indent(self, text_after, _line) {
  match self.context {
    None => Some(0)
    Some(cx) => {
      let closing = closing_re.matches(text_after)
      match cx.align {
        Some(a) => Some(a - (if closing { 1 } else { 0 }))
        None => Some(cx.indented + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
impl @mode.ModeState for SwiftState with fn get(self, key) {
  match key {
    "indented" => Json::number(self.indented.to_double())
    "prev" =>
      match self.prev {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn swift_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "swift",
    _ => {
      let st : SwiftState = {
        indent_unit: config.indent_unit,
        prev: None,
        context: None,
        indented: 0,
        tokenize: [],
      }
      st
    },
    has_indent=true,
    electric_input=re("^\\s*[\\)\\}\\]]$"),
    line_comment="//",
    block_comment_start="/*",
    block_comment_end="*/",
    props={
      "fold": Json::string("brace"),
      "closeBrackets": Json::string("()[]{}''\"\"``"),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("swift", swift_mode)
  @mode.define_mime("text/x-swift", @mode.ModeSpec::new("swift"))
}

///|
fn init {
  register()
}
