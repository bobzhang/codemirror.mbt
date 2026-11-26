// Groovy mode (port of mode/groovy/groovy.js).

///|
using @js {type RegExp}

///|
fn words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = words(
  "abstract as assert boolean break byte case catch char class const continue def default " +
  "do double else enum extends final finally float for goto if implements import in " +
  "instanceof int interface long native new package private protected public return " +
  "short static strictfp super switch synchronized threadsafe throw throws trait transient " +
  "try void volatile while",
)

///|
let block_keywords : Map[String, Unit] = words(
  "catch class def do else enum finally for if interface switch trait try while",
)

///|
let standalone_keywords : Map[String, Unit] = words("return break continue")

///|
let atoms : Map[String, Unit] = words("null true false this")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let exp_re : RegExp = RegExp::new("eE")

///|
let exp_sign_re : RegExp = RegExp::new("\\+\\-")

///|
let op_start_re : RegExp = RegExp::new("[+\\-*&%=<>!?|\\/~]")

///|
let op_re : RegExp = RegExp::new("[+\\-*&%=<>|~]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
let annotation_re : RegExp = RegExp::new("[\\w\\$_\\.]")

///|
let word_start_re : RegExp = RegExp::new("^\\w")

///|
let deref_re : RegExp = RegExp::new("^(\\.|[\\w\\$_]+)")

///|
let deref_word_re : RegExp = RegExp::new("^[\\w$_]")

///|
let deref_dot_re : RegExp = RegExp::new("^\\.")

///|
let expr_punc_re : RegExp = RegExp::new("[\\.\\[\\{\\(,;:]")

///|
priv enum Tok {
  Base
  Str(String, Bool)
  /// The brace depth is shared between copies, like the original's closure
  /// variable.
  BaseUntilBrace(Ref[Int32])
  VariableDeref
  Comment
}

///|
fn Tok::is_base(self : Tok) -> Bool {
  self is (Base | BaseUntilBrace(_))
}

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct GroovyState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  tokenize : Array[Tok]
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
  mut last_token : String?
}

///|
fn top(state : GroovyState) -> Tok {
  state.tokenize[state.tokenize.length() - 1]
}

///|
fn expect_expression(last : String?, newline : Bool) -> Bool {
  match last {
    None => true
    Some(l) =>
      l == "" ||
      l == "operator" ||
      l == "->" ||
      expr_punc_re.matches(l) ||
      l == "newstatement" ||
      l == "keyword" ||
      l == "proplabel" ||
      (l == "standalone" && !newline)
  }
}

///|
fn token_base(stream : @mode.StringStream, state : GroovyState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    return start_string(ch, stream, state)
  }
  if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    return None
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    if stream.eat_re(exp_re) is Some(_) {
      ignore(stream.eat_re(exp_sign_re))
      ignore(stream.eat_while_re(digit_re))
    }
    return Some("number")
  }
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize.push(Comment)
      return token_comment(stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
    if expect_expression(state.last_token, false) {
      return start_string(ch, stream, state)
    }
  }
  if ch == "-" && stream.eat(">") is Some(_) {
    state.cur_punc.val = Some("->")
    return None
  }
  if op_start_re.matches(ch) {
    ignore(stream.eat_while_re(op_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  if ch == "@" {
    ignore(stream.eat_while_re(annotation_re))
    return Some("meta")
  }
  if state.last_token == Some(".") {
    return Some("property")
  }
  if stream.eat(":") is Some(_) {
    state.cur_punc.val = Some("proplabel")
    return Some("property")
  }
  let cur = stream.current()
  if atoms.contains(cur) {
    return Some("atom")
  }
  if keywords.contains(cur) {
    if block_keywords.contains(cur) {
      state.cur_punc.val = Some("newstatement")
    } else if standalone_keywords.contains(cur) {
      state.cur_punc.val = Some("standalone")
    }
    return Some("keyword")
  }
  Some("variable")
}

///|
fn start_string(
  quote : String,
  stream : @mode.StringStream,
  state : GroovyState,
) -> String? {
  let mut triple_quoted = false
  if quote != "/" && stream.eat(quote) is Some(_) {
    if stream.eat(quote) is Some(_) {
      triple_quoted = true
    } else {
      return Some("string")
    }
  }
  let t = Str(quote, triple_quoted)
  state.tokenize.push(t)
  run(t, stream, state)
}

///|
fn token_comment(stream : @mode.StringStream, state : GroovyState) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if ch == "/" && maybe_end {
      ignore(state.tokenize.pop())
      break
    }
    maybe_end = ch == "*"
  }
  Some("comment")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : GroovyState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => token_comment(stream, state)
    Str(quote, triple_quoted) => {
      let mut escaped = false
      let mut end = !triple_quoted
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          if !triple_quoted {
            break
          }
          if stream.match_str(quote + quote) {
            end = true
            break
          }
        }
        if quote == "\"" && next == "$" && !escaped {
          if stream.eat("{") is Some(_) {
            state.tokenize.push(BaseUntilBrace({ val: 1, }))
            return Some("string")
          } else if stream.matches(word_start_re, consume=false) {
            state.tokenize.push(VariableDeref)
            return Some("string")
          }
        }
        escaped = !escaped && next == "\\"
      }
      if end {
        ignore(state.tokenize.pop())
      }
      Some("string")
    }
    BaseUntilBrace(depth) => {
      if stream.peek() == Some("}") {
        depth.val -= 1
        if depth.val == 0 {
          ignore(state.tokenize.pop())
          return run(top(state), stream, state)
        }
      } else if stream.peek() == Some("{") {
        depth.val += 1
      }
      token_base(stream, state)
    }
    VariableDeref => {
      let next = stream.match_re(deref_re)
      let is_dot = match next {
        Some(m) => m.text() == "."
        None => false
      }
      if next is None ||
        !stream.matches(if is_dot { deref_word_re } else { deref_dot_re }) {
        ignore(state.tokenize.pop())
      }
      if next is None {
        return run(top(state), stream, state)
      }
      if is_dot {
        None
      } else {
        Some("variable")
      }
    }
  }
}

///|
fn push_context(state : GroovyState, col : Int32, type_ : String) -> Ctx {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : GroovyState) -> Ctx {
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  state.context
}

///|
impl @mode.ModeState for GroovyState with fn copy(self) {
  { ..self, tokenize: self.tokenize.copy(), }
}

///|
impl @mode.ModeState for GroovyState with fn token(self, stream) {
  let state = self
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
    // Automatic semicolon insertion
    if ctx.type_ == "statement" && !expect_expression(state.last_token, true) {
      ignore(pop_context(state))
      ctx = state.context
    }
  }
  if stream.eat_space() {
    return None
  }
  state.cur_punc.val = None
  let style = run(top(state), stream, state)
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(state))
  } else if cur_punc == Some("->") &&
    ctx.type_ == "statement" &&
    (match ctx.prev {
      Some(p) => p.type_ == "}"
      None => false
    }) {
    // Handle indentation for {x -> \n ... }
    ignore(pop_context(state))
    state.context.align = Some(false)
  } else if cur_punc == Some("{") {
    ignore(push_context(state, stream.column(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, stream.column(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, stream.column(), ")"))
  } else if cur_punc == Some("}") {
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
    if ctx.type_ == "}" {
      ctx = pop_context(state)
    }
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
  } else if cur_punc == Some(ctx.type_) {
    ignore(pop_context(state))
  } else if ctx.type_ == "}" ||
    ctx.type_ == "top" ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  state.last_token = match cur_punc {
    Some(p) if p != "" => Some(p)
    _ => style
  }
  style
}

///|
impl @mode.ModeState for GroovyState with fn indent(self, text_after, _line) {
  if !top(self).is_base() {
    return None
  }
  let first_char = @js.str_char_at(text_after, 0)
  let mut ctx = self.context
  if ctx.type_ == "statement" && !expect_expression(self.last_token, true) {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" {
    Some(ctx.indented + (if first_char == "{" { 0 } else { self.indent_unit }))
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("groovy", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "groovy",
      basecolumn => {
        let st : GroovyState = {
          indent_unit: config.indent_unit,
          cur_punc,
          tokenize: [Base],
          context: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            type_: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
          start_of_line: true,
          last_token: None,
        }
        st
      },
      has_indent=true,
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={
        "closeBrackets": { "triples": "'\"" },
        "fold": Json::string("brace"),
      },
    )
  })
  @mode.define_mime("text/x-groovy", @mode.ModeSpec::new("groovy"))
}

///|
fn init {
  register()
}
