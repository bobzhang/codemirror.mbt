// Haxe and hxml modes (port of mode/haxe/haxe.js).

///|
using @js {type RegExp}

///|
fn keyword(word : String) -> (String, String)? {
  match word {
    "if" | "while" => Some(("keyword a", "keyword"))
    "else" | "do" | "try" => Some(("keyword b", "keyword"))
    "return" | "break" | "continue" | "new" | "throw" =>
      Some(("keyword c", "keyword"))
    "var" => Some(("var", "keyword"))
    "inline" | "static" | "public" | "private" =>
      Some(("attribute", "attribute"))
    "using" | "import" => Some(("import", "keyword"))
    "cast" => Some(("cast", "keyword"))
    "macro" => Some(("macro", "keyword"))
    "function" => Some(("function", "keyword"))
    "catch" => Some(("catch", "keyword"))
    "untyped" => Some(("untyped", "keyword"))
    "callback" => Some(("cb", "keyword"))
    "for" => Some(("for", "keyword"))
    "switch" => Some(("switch", "keyword"))
    "case" => Some(("case", "keyword"))
    "default" => Some(("default", "keyword"))
    "in" => Some(("operator", "keyword"))
    "never" => Some(("property_access", "keyword"))
    "trace" => Some(("trace", "keyword"))
    "class"
    | "abstract"
    | "enum"
    | "interface"
    | "typedef"
    | "extends"
    | "implements"
    | "dynamic" => Some(("typedef", "keyword"))
    "true" | "false" | "null" => Some(("atom", "atom"))
    _ => None
  }
}

///|
let is_operator_char : RegExp = RegExp::new("[+\\-*&%=<>!?|]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let x_re : RegExp = RegExp::new("x", flags="i")

///|
let hex_re : RegExp = RegExp::new("[\\da-f]", flags="i")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new(
  "^\\d*(?:\\.\\d*(?!\\.))?(?:[eE][+\\-]?\\d+)?",
)

///|
let slash_re : RegExp = RegExp::new("\\/")

///|
let re_flags_re : RegExp = RegExp::new("[gimsu]")

///|
let colon_re : RegExp = RegExp::new(":")

///|
let word_re : RegExp = RegExp::new("[\\w_]")

///|
let upper_re : RegExp = RegExp::new("[A-Z]")

///|
let lower_re : RegExp = RegExp::new("[a-z]")

///|
let type_word_re : RegExp = RegExp::new("[\\w_<>]")

///|
let inc_dec_re : RegExp = RegExp::new("\\+\\+|--")

///|
let closing_re : RegExp = RegExp::new("[;\\}\\)\\],]")

///|
let re_allowed_re : RegExp = RegExp::new("^[\\[{}\\(,;:]$")

///|
let case_re : RegExp = RegExp::new("^(?:case|default)\\b")

///|
priv struct Var {
  name : String
  next : Var?
}

///|
priv struct Ctx {
  prev : Ctx?
  vars : Var?
}

///|
priv struct Lexical {
  indented : Int32
  column : Int32
  ty : String
  mut align : Bool?
  prev : Lexical?
  info : String?
}

///|
/// `importedtypes` starts as an array of type names and becomes a linked
/// list once a type is registered (after which `imported` never matches).
priv enum Imported {
  Defaults(Array[String])
  Registered(Var)
}

///|
priv enum Tok {
  Base
  Str(String)
  Comment
}

///|
priv enum Comb {
  Statement
  Expression
  MaybeExpression
  MaybeOperator
  MaybeAttribute
  MetaDef
  MetaArgs
  ImportDef
  TypeDef
  MaybeLabel
  Property
  ObjProp
  CommaSep(Comb, String)
  Proceed(Comb, String)
  Block
  VarDef1
  VarDef2
  ForSpec1
  ForIn
  FunctionDef
  TypeUse
  TypeString
  TypeProp
  FunArg
  Expect(String)
  PushContext
  PopContext
  PushLex(String, String?)
  PopLex
}

///|
fn Comb::is_lex(self : Comb) -> Bool {
  self is (PopContext | PushLex(_, _) | PopLex)
}

///|
priv struct Conf {
  indent_unit : Int32
  mut cx_state : HaxeState?
  mut cx_stream : @mode.StringStream?
  mut cx_marked : String?
}

///|
priv struct HaxeState {
  conf : Conf
  mut tokenize : Tok
  mut re_allowed : Bool
  mut kw_allowed : Bool
  cc : Array[Comb]
  mut lexical : Lexical
  mut local_vars : Var?
  mut importedtypes : Imported
  mut context : Ctx?
  mut indented : Int32
  mut global_vars : Var?
}

///|
/// A token: (style, type, content).
priv struct Ret {
  style : String?
  ty : String
  content : String?
}

///|
fn ret(ty : String, style? : String, content? : String) -> Ret {
  { style, ty, content, }
}

///|
fn to_unescaped(stream : @mode.StringStream, end : String) -> Bool {
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == end && !escaped {
      return true
    }
    escaped = !escaped && next == "\\"
  }
  false
}

///|
fn run_tok(tok : Tok, stream : @mode.StringStream, state : HaxeState) -> Ret {
  match tok {
    Base => token_base(stream, state)
    Str(quote) => {
      if to_unescaped(stream, quote) {
        state.tokenize = Base
      }
      ret("string", style="string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      ret("comment", style="comment")
    }
  }
}

///|
fn chain(stream : @mode.StringStream, state : HaxeState, f : Tok) -> Ret {
  state.tokenize = f
  run_tok(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : HaxeState) -> Ret {
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    chain(stream, state, Str(ch))
  } else if punc_re.matches(ch) {
    ret(ch)
  } else if ch == "0" && stream.eat_re(x_re) is Some(_) {
    ignore(stream.eat_while_re(hex_re))
    ret("number", style="number")
  } else if digit_re.matches(ch) ||
    (ch == "-" && stream.eat_re(digit_re) is Some(_)) {
    ignore(stream.matches(number_re))
    ret("number", style="number")
  } else if state.re_allowed && ch == "~" && stream.eat_re(slash_re) is Some(_) {
    ignore(to_unescaped(stream, "/"))
    ignore(stream.eat_while_re(re_flags_re))
    ret("regexp", style="string-2")
  } else if ch == "/" {
    if stream.eat("*") is Some(_) {
      chain(stream, state, Comment)
    } else if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      ret("comment", style="comment")
    } else {
      ignore(stream.eat_while_re(is_operator_char))
      ret("operator", content=stream.current())
    }
  } else if ch == "#" {
    stream.skip_to_end()
    ret("conditional", style="meta")
  } else if ch == "@" {
    ignore(stream.eat_re(colon_re))
    ignore(stream.eat_while_re(word_re))
    ret("metadata", style="meta")
  } else if is_operator_char.matches(ch) {
    ignore(stream.eat_while_re(is_operator_char))
    ret("operator", content=stream.current())
  } else if upper_re.matches(ch) {
    ignore(stream.eat_while_re(type_word_re))
    ret("type", style="variable-3", content=stream.current())
  } else {
    ignore(stream.eat_while_re(word_re))
    let word = stream.current()
    match keyword(word) {
      Some((ty, style)) if state.kw_allowed => ret(ty, style~, content=word)
      _ => ret("variable", style="variable", content=word)
    }
  }
}

// Parser

///|
fn is_atomic(ty : String) -> Bool {
  ty is ("atom" | "number" | "variable" | "string" | "regexp")
}

///|
fn in_list(name : String, list : Var?) -> Bool {
  let mut v = list
  while v is Some(x) {
    if x.name == name {
      return true
    }
    v = x.next
  }
  false
}

///|
fn imported(state : HaxeState, typename : String) -> Bool {
  if lower_re.matches(@js.str_char_at(typename, 0)) {
    return false
  }
  match state.importedtypes {
    Defaults(arr) => arr.contains(typename)
    Registered(_) => false
  }
}

///|
fn parse_haxe(
  state : HaxeState,
  style : String?,
  ty : String,
  content : String?,
  stream : @mode.StringStream,
) -> String? {
  let conf = state.conf
  conf.cx_state = Some(state)
  conf.cx_stream = Some(stream)
  conf.cx_marked = None
  if state.lexical.align is None {
    state.lexical.align = Some(true)
  }
  while true {
    let combinator = match state.cc.pop() {
      Some(c) => c
      None => Statement
    }
    if run_comb(conf, combinator, ty, content) {
      while state.cc.length() > 0 && state.cc[state.cc.length() - 1].is_lex() {
        let c = state.cc.pop().unwrap()
        ignore(run_comb(conf, c, "", None))
      }
      match conf.cx_marked {
        Some(m) => return Some(m)
        None => ()
      }
      if ty == "variable" {
        let c = content.unwrap_or("")
        if in_list(c, state.local_vars) {
          return Some("variable-2")
        }
        if imported(state, c) {
          return Some("variable-3")
        }
      }
      return style
    }
  }
  style
}

///|
fn cx(conf : Conf) -> HaxeState {
  conf.cx_state.unwrap()
}

///|
fn pass(conf : Conf, combs : Array[Comb]) -> Bool {
  let cc = cx(conf).cc
  for i = combs.length() - 1; i >= 0; i = i - 1 {
    cc.push(combs[i])
  }
  false
}

///|
fn cont(conf : Conf, combs : Array[Comb]) -> Bool {
  ignore(pass(conf, combs))
  true
}

///|
fn register_import(conf : Conf, importname : String) -> Unit {
  let state = cx(conf)
  match state.importedtypes {
    Registered(list) => if in_list(importname, Some(list)) { return }
    Defaults(_) => ()
  }
  let next = match state.importedtypes {
    Registered(list) => Some(list)
    Defaults(_) => None
  }
  state.importedtypes = Registered({ name: importname, next, })
}

///|
fn register(conf : Conf, varname : String) -> Unit {
  let state = cx(conf)
  if state.context is Some(_) {
    conf.cx_marked = Some("def")
    if in_list(varname, state.local_vars) {
      return
    }
    state.local_vars = Some({ name: varname, next: state.local_vars, })
  } else if state.global_vars is Some(_) {
    if in_list(varname, state.global_vars) {
      return
    }
    state.global_vars = Some({ name: varname, next: state.global_vars, })
  }
}

///|
let default_vars : Var = { name: "this", next: None, }

///|
fn starts_upper(value : String?) -> Bool {
  match value {
    Some(v) => upper_re.matches(@js.str_char_at(v, 0))
    None => false
  }
}

///|
/// Run a combinator. Returns true when the token was consumed ("cont").
fn run_comb(conf : Conf, c : Comb, ty : String, value : String?) -> Bool {
  match c {
    PushContext => {
      let st = cx(conf)
      if st.context is None {
        st.local_vars = Some(default_vars)
      }
      st.context = Some({ prev: st.context, vars: st.local_vars, })
      false
    }
    PopContext => {
      let st = cx(conf)
      match st.context {
        Some(c) => {
          st.local_vars = c.vars
          st.context = c.prev
        }
        None => ()
      }
      false
    }
    PushLex(t, info) => {
      let st = cx(conf)
      st.lexical = {
        indented: st.indented,
        column: conf.cx_stream.unwrap().column(),
        ty: t,
        align: None,
        prev: Some(st.lexical),
        info,
      }
      false
    }
    PopLex => {
      let st = cx(conf)
      match st.lexical.prev {
        Some(p) => {
          if st.lexical.ty == ")" {
            st.indented = st.lexical.indented
          }
          st.lexical = p
        }
        None => ()
      }
      false
    }
    Expect(wanted) =>
      if ty == wanted {
        cont(conf, [])
      } else if wanted == ";" {
        pass(conf, [])
      } else {
        cont(conf, [c])
      }
    Statement =>
      match ty {
        "@" => cont(conf, [MetaDef])
        "var" =>
          cont(conf, [PushLex("vardef", None), VarDef1, Expect(";"), PopLex])
        "keyword a" =>
          cont(conf, [PushLex("form", None), Expression, Statement, PopLex])
        "keyword b" => cont(conf, [PushLex("form", None), Statement, PopLex])
        "{" =>
          cont(conf, [
            PushLex("}", None),
            PushContext,
            Block,
            PopLex,
            PopContext,
          ])
        ";" => cont(conf, [])
        "attribute" => cont(conf, [MaybeAttribute])
        "function" => cont(conf, [FunctionDef])
        "for" =>
          cont(conf, [
            PushLex("form", None),
            Expect("("),
            PushLex(")", None),
            ForSpec1,
            Expect(")"),
            PopLex,
            Statement,
            PopLex,
          ])
        "variable" => cont(conf, [PushLex("stat", None), MaybeLabel])
        "switch" =>
          cont(conf, [
            PushLex("form", None),
            Expression,
            PushLex("}", Some("switch")),
            Expect("{"),
            Block,
            PopLex,
            PopLex,
          ])
        "case" => cont(conf, [Expression, Expect(":")])
        "default" => cont(conf, [Expect(":")])
        "catch" =>
          cont(conf, [
            PushLex("form", None),
            PushContext,
            Expect("("),
            FunArg,
            Expect(")"),
            Statement,
            PopLex,
            PopContext,
          ])
        "import" => cont(conf, [ImportDef, Expect(";")])
        "typedef" => cont(conf, [TypeDef])
        _ =>
          pass(conf, [PushLex("stat", None), Expression, Expect(";"), PopLex])
      }
    Expression =>
      if is_atomic(ty) {
        cont(conf, [MaybeOperator])
      } else {
        match ty {
          "type" => cont(conf, [MaybeOperator])
          "function" => cont(conf, [FunctionDef])
          "keyword c" => cont(conf, [MaybeExpression])
          "(" =>
            cont(conf, [
              PushLex(")", None),
              MaybeExpression,
              Expect(")"),
              PopLex,
              MaybeOperator,
            ])
          "operator" => cont(conf, [Expression])
          "[" =>
            cont(conf, [
              PushLex("]", None),
              CommaSep(MaybeExpression, "]"),
              PopLex,
              MaybeOperator,
            ])
          "{" =>
            cont(conf, [
              PushLex("}", None),
              CommaSep(ObjProp, "}"),
              PopLex,
              MaybeOperator,
            ])
          _ => cont(conf, [])
        }
      }
    MaybeExpression =>
      if closing_re.matches(ty) {
        pass(conf, [])
      } else {
        pass(conf, [Expression])
      }
    MaybeOperator =>
      if ty == "operator" && inc_dec_re.matches(value.unwrap_or("undefined")) {
        cont(conf, [MaybeOperator])
      } else if ty == "operator" || ty == ":" {
        cont(conf, [Expression])
      } else if ty == ";" {
        false
      } else if ty == "(" {
        cont(conf, [
          PushLex(")", None),
          CommaSep(Expression, ")"),
          PopLex,
          MaybeOperator,
        ])
      } else if ty == "." {
        cont(conf, [Property, MaybeOperator])
      } else if ty == "[" {
        cont(conf, [
          PushLex("]", None),
          Expression,
          Expect("]"),
          PopLex,
          MaybeOperator,
        ])
      } else {
        false
      }
    MaybeAttribute =>
      match ty {
        "attribute" => cont(conf, [MaybeAttribute])
        "function" => cont(conf, [FunctionDef])
        "var" => cont(conf, [VarDef1])
        _ => false
      }
    MetaDef =>
      match ty {
        ":" | "variable" => cont(conf, [MetaDef])
        "(" =>
          cont(conf, [
            PushLex(")", None),
            CommaSep(MetaArgs, ")"),
            PopLex,
            Statement,
          ])
        _ => false
      }
    MetaArgs => if ty == "variable" { cont(conf, []) } else { false }
    ImportDef =>
      if ty == "variable" && starts_upper(value) {
        register_import(conf, value.unwrap())
        cont(conf, [])
      } else if ty == "variable" ||
        ty == "property" ||
        ty == "." ||
        value == Some("*") {
        cont(conf, [ImportDef])
      } else {
        false
      }
    TypeDef =>
      if ty == "variable" && starts_upper(value) {
        register_import(conf, value.unwrap())
        cont(conf, [])
      } else if ty == "type" && starts_upper(value) {
        cont(conf, [])
      } else {
        false
      }
    MaybeLabel =>
      if ty == ":" {
        cont(conf, [PopLex, Statement])
      } else {
        pass(conf, [MaybeOperator, Expect(";"), PopLex])
      }
    Property =>
      if ty == "variable" {
        conf.cx_marked = Some("property")
        cont(conf, [])
      } else {
        false
      }
    ObjProp => {
      if ty == "variable" {
        conf.cx_marked = Some("property")
      }
      if is_atomic(ty) {
        cont(conf, [Expect(":"), Expression])
      } else {
        false
      }
    }
    CommaSep(what, end) =>
      if ty == end {
        cont(conf, [])
      } else {
        pass(conf, [what, Proceed(what, end)])
      }
    Proceed(what, end) =>
      if ty == "," {
        cont(conf, [what, c])
      } else if ty == end {
        cont(conf, [])
      } else {
        cont(conf, [Expect(end)])
      }
    Block =>
      if ty == "}" {
        cont(conf, [])
      } else {
        pass(conf, [Statement, Block])
      }
    VarDef1 =>
      if ty == "variable" {
        register(conf, value.unwrap_or("undefined"))
        cont(conf, [TypeUse, VarDef2])
      } else {
        cont(conf, [])
      }
    VarDef2 =>
      if value == Some("=") {
        cont(conf, [Expression, VarDef2])
      } else if ty == "," {
        cont(conf, [VarDef1])
      } else {
        false
      }
    ForSpec1 =>
      if ty == "variable" {
        register(conf, value.unwrap_or("undefined"))
        cont(conf, [ForIn, Expression])
      } else {
        pass(conf, [])
      }
    ForIn => if value == Some("in") { cont(conf, []) } else { false }
    FunctionDef =>
      // function names starting with upper-case letters are recognised as
      // types, so cludging them together here.
      if ty == "variable" || ty == "type" {
        register(conf, value.unwrap_or("undefined"))
        cont(conf, [FunctionDef])
      } else if value == Some("new") {
        cont(conf, [FunctionDef])
      } else if ty == "(" {
        cont(conf, [
          PushLex(")", None),
          PushContext,
          CommaSep(FunArg, ")"),
          PopLex,
          TypeUse,
          Statement,
          PopContext,
        ])
      } else {
        false
      }
    TypeUse => if ty == ":" { cont(conf, [TypeString]) } else { false }
    TypeString =>
      match ty {
        "type" | "variable" => cont(conf, [])
        "{" => cont(conf, [PushLex("}", None), CommaSep(TypeProp, "}"), PopLex])
        _ => false
      }
    TypeProp => if ty == "variable" { cont(conf, [TypeUse]) } else { false }
    FunArg =>
      if ty == "variable" {
        register(conf, value.unwrap_or("undefined"))
        cont(conf, [TypeUse])
      } else {
        false
      }
  }
}

///|
impl @mode.ModeState for HaxeState with fn copy(self) {
  { ..self, cc: self.cc.copy(), }
}

///|
impl @mode.ModeState for HaxeState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    if state.lexical.align is None {
      state.lexical.align = Some(false)
    }
    state.indented = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let r = run_tok(state.tokenize, stream, state)
  let ty = r.ty
  if ty == "comment" {
    return r.style
  }
  state.re_allowed = ty == "operator" ||
    ty == "keyword c" ||
    re_allowed_re.matches(ty)
  state.kw_allowed = ty != "."
  parse_haxe(state, r.style, ty, r.content, stream)
}

///|
impl @mode.ModeState for HaxeState with fn indent(self, text_after, _line) {
  let state = self
  let indent_unit = state.conf.indent_unit
  if !(state.tokenize is Base) {
    return Some(0)
  }
  let first_char = @js.str_char_at(text_after, 0)
  let mut lexical = state.lexical
  if lexical.ty == "stat" && first_char == "}" {
    match lexical.prev {
      Some(p) => lexical = p
      None => ()
    }
  }
  let ty = lexical.ty
  let closing = first_char == ty
  if ty == "vardef" {
    Some(lexical.indented + 4)
  } else if ty == "form" && first_char == "{" {
    Some(lexical.indented)
  } else if ty == "stat" || ty == "form" {
    Some(lexical.indented + indent_unit)
  } else if lexical.info == Some("switch") && !closing {
    Some(
      lexical.indented +
      (if case_re.matches(text_after) { indent_unit } else { 2 * indent_unit }),
    )
  } else if lexical.align == Some(true) {
    Some(lexical.column + (if closing { 0 } else { 1 }))
  } else {
    Some(lexical.indented + (if closing { 0 } else { indent_unit }))
  }
}

///|
/// Converts a `{name, next}` linked list given in the mode options.
fn vars_of_json(j : Json?) -> Var? {
  match j {
    Some(Object(o)) =>
      Some({
        name: match o.get("name") {
          Some(String(s)) => s
          _ => "undefined"
        },
        next: vars_of_json(o.get("next")),
      })
    _ => None
  }
}

///|
pub fn register_modes() -> Unit {
  @mode.define_mode("haxe", (config, spec) => {
    let conf : Conf = {
      indent_unit: config.indent_unit,
      cx_state: None,
      cx_stream: None,
      cx_marked: None,
    }
    let local_vars = vars_of_json(spec.get("localVars"))
    let global_vars = vars_of_json(spec.get("globalVars"))
    @mode.Mode::new(
      "haxe",
      basecolumn => {
        let st : HaxeState = {
          conf,
          tokenize: Base,
          re_allowed: true,
          kw_allowed: true,
          cc: [],
          lexical: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            ty: "block",
            align: Some(false),
            prev: None,
            info: None,
          },
          local_vars,
          importedtypes: Defaults([
            "Int", "Float", "String", "Void", "Std", "Bool", "Dynamic", "Array",
          ]),
          context: if local_vars is Some(_) {
            Some({ prev: None, vars: local_vars, })
          } else {
            None
          },
          indented: 0,
          global_vars,
        }
        st
      },
      has_indent=true,
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  @mode.define_mime("text/x-haxe", @mode.ModeSpec::new("haxe"))
  @mode.define_mode("hxml", (_, _) => {
    @mode.Mode::new(
      "hxml",
      _ => {
        let st : HxmlState = { define: false, in_string: false, }
        st
      },
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-hxml", @mode.ModeSpec::new("hxml"))
}

///|
priv struct HxmlState {
  mut define : Bool
  mut in_string : Bool
}

///|
let dash_re : RegExp = RegExp::new("-")

///|
let d_re : RegExp = RegExp::new("[D]")

///|
let alpha_re : RegExp = RegExp::new("[A-Z]", flags="i")

///|
impl @mode.ModeState for HxmlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for HxmlState with fn token(self, stream) {
  let state = self
  let ch = stream.peek()
  let sol = stream.sol()
  // comments
  if ch == Some("#") {
    stream.skip_to_end()
    return Some("comment")
  }
  if sol && ch == Some("-") {
    let mut style = "variable-2"
    ignore(stream.eat_re(dash_re))
    if stream.peek() == Some("-") {
      ignore(stream.eat_re(dash_re))
      style = "keyword a"
    }
    if stream.peek() == Some("D") {
      ignore(stream.eat_re(d_re))
      style = "keyword c"
      state.define = true
    }
    ignore(stream.eat_while_re(alpha_re))
    return Some(style)
  }
  let ch = stream.peek()
  if !state.in_string && ch == Some("'") {
    state.in_string = true
    ignore(stream.next())
  }
  if state.in_string {
    if !stream.skip_to("'") {
      stream.skip_to_end()
    }
    if stream.peek() == Some("'") {
      ignore(stream.next())
      state.in_string = false
    }
    return Some("string")
  }
  ignore(stream.next())
  None
}

///|
fn init {
  register_modes()
}
