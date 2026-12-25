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
  Str(UInt16)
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
struct State {
  indent_unit : Int32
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
fn initial(
  base_column : Int32,
  indent_unit : Int32,
  local_vars : Var?,
  global_vars : Var?,
) -> State {
  {
    indent_unit,
    tokenize: Base,
    re_allowed: true,
    kw_allowed: true,
    cc: [],
    lexical: {
      indented: base_column - indent_unit,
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
}

///|
/// Start a Haxe document with its initial indentation.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  base_column~ : Int32 = 0,
  indent_unit~ : Int32 = 2,
) -> State {
  initial(base_column, indent_unit, None, None)
}

///|
priv struct Parse {
  state : State
  column : () -> Int32
  mut marked : String?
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
fn imported(state : State, typename : String) -> Bool {
  if typename.get(0) is Some('a'..<='z') {
    return false
  }
  match state.importedtypes {
    Defaults(arr) => arr.contains(typename)
    Registered(_) => false
  }
}

///|
fn parse_haxe(
  state : State,
  style : String?,
  ty : String,
  content : String?,
  column : () -> Int32,
) -> String? {
  let conf : Parse = { state, column, marked: None, }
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
      match conf.marked {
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
fn pass(conf : Parse, combs : Array[Comb]) -> Bool {
  let cc = conf.state.cc
  for i = combs.length() - 1; i >= 0; i = i - 1 {
    cc.push(combs[i])
  }
  false
}

///|
fn cont(conf : Parse, combs : Array[Comb]) -> Bool {
  ignore(pass(conf, combs))
  true
}

///|
fn register_import(conf : Parse, importname : String) -> Unit {
  let state = conf.state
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
fn register(conf : Parse, varname : String) -> Unit {
  let state = conf.state
  if state.context is Some(_) {
    conf.marked = Some("def")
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
    Some(v) => v.get(0) is Some('A'..<='Z')
    None => false
  }
}

///|
/// Run a combinator. Returns true when the token was consumed ("cont").
fn run_comb(conf : Parse, c : Comb, ty : String, value : String?) -> Bool {
  match c {
    PushContext => {
      let st = conf.state
      if st.context is None {
        st.local_vars = Some(default_vars)
      }
      st.context = Some({ prev: st.context, vars: st.local_vars, })
      false
    }
    PopContext => {
      let st = conf.state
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
      let st = conf.state
      st.lexical = {
        indented: st.indented,
        column: (conf.column)(),
        ty: t,
        align: None,
        prev: Some(st.lexical),
        info,
      }
      false
    }
    PopLex => {
      let st = conf.state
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
      if ty is (";" | "}" | ")" | "]" | ",") {
        pass(conf, [])
      } else {
        pass(conf, [Expression])
      }
    MaybeOperator =>
      if ty == "operator" &&
        value is Some(v) &&
        (v.contains("++") || v.contains("--")) {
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
        conf.marked = Some("property")
        cont(conf, [])
      } else {
        false
      }
    ObjProp => {
      if ty == "variable" {
        conf.marked = Some("property")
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
fn State::read(
  self : State,
  stream : Cursor,
  sol : Bool,
  indentation : () -> Int32,
  column : () -> Int32,
) -> String? {
  let state = self
  if sol {
    if state.lexical.align is None {
      state.lexical.align = Some(false)
    }
    state.indented = indentation()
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
    ty is ("[" | "{" | "}" | "(" | "," | ";" | ":")
  state.kw_allowed = ty != "."
  parse_haxe(state, r.style, ty, r.content, column)
}

///|
/// Return the editor indentation hint before a physical line.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  let state = self
  let indent_unit = state.indent_unit
  if !(state.tokenize is Base) {
    return 0
  }
  let first_char = text_after.get(0)
  let mut lexical = state.lexical
  if lexical.ty == "stat" && first_char == Some('}') {
    match lexical.prev {
      Some(p) => lexical = p
      None => ()
    }
  }
  let ty = lexical.ty
  let closing = ty.length() == 1 && ty.get(0) == first_char
  if ty == "vardef" {
    lexical.indented + 4
  } else if ty == "form" && first_char == Some('{') {
    lexical.indented
  } else if ty == "stat" || ty == "form" {
    lexical.indented + indent_unit
  } else if lexical.info == Some("switch") && !closing {
    lexical.indented +
    (if case_or_default(text_after) { indent_unit } else { 2 * indent_unit })
  } else if lexical.align == Some(true) {
    lexical.column + (if closing { 0 } else { 1 })
  } else {
    lexical.indented + (if closing { 0 } else { indent_unit })
  }
}

///|
fn case_or_default(line : String) -> Bool {
  (line.has_prefix("case") && !(line.get(4) is Some(n) && @lexer.ascii_word(n))) ||
  (
    line.has_prefix("default") &&
    !(line.get(7) is Some(n) && @lexer.ascii_word(n))
  )
}

///|
/// Tokenize one line, carrying parser and lexical state to the next. Spans
/// use half-open UTF-16 offsets on Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @haxe.State::new().tokenize_line("class Demo")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let input = @tokenizer.Line::new(line, tab_size~)
  let cursor : Cursor = { line, start: 0, pos: 0, }
  @lexer.spans_from_code_units(line, pos => {
    cursor.start = pos
    cursor.pos = pos
    let k = self.read(cursor, pos == 0, () => input.indentation(), () => {
      input.column(pos)
    })
    (cursor.pos, k)
  })
}

///|
/// Highlight a Haxe document including empty and trailing lines.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Fork the parser and its indentation contexts.
pub fn State::copy(self : State) -> State {
  let mut lexical = self.lexical
  let frames = []
  while lexical.prev is Some(parent) {
    frames.push(lexical)
    lexical = parent
  }
  lexical = { ..lexical, }
  for frame in frames.rev_iter() {
    lexical = { ..frame, prev: Some(lexical), }
  }
  { ..self, cc: self.cc.copy(), lexical, }
}

///|
/// CodeMirror 5 shares pending alignment decisions between editor checkpoints.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, cc: self.cc.copy(), }
}

///|
/// Prepare reusable initial scopes for documents opened with configured names.
pub fn state_factory(
  indent_unit~ : Int32,
  local_vars~ : Array[String],
  global_vars~ : Array[String],
) -> (Int32) -> State {
  fn names(items : Array[String]) -> Var? {
    let mut head : Var? = None
    for name in items.rev_iter() {
      head = Some({ name, next: head, })
    }
    head
  }
  let locals = names(local_vars)
  let globals = names(global_vars)
  base => initial(base, indent_unit, locals, globals)
}

///|
/// Read one raw UTF-16 token with the host's layout information.
pub fn State::read_token(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  sol~ : Bool,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let cursor : Cursor = { line, start, pos, }
  let style = self.read(cursor, sol, indentation, column)
  (cursor.pos, style)
}
