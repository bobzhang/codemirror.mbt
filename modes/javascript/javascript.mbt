///|
priv struct Conf {
  indent_unit : Int32
  statement_indent : Int32?
  jsonld_mode : Bool
  json_mode : Bool
  track_scope : Bool
  is_ts : Bool
  word_at : (String, Int32) -> Bool
  double_indent_switch : Bool
  // Scratch variables of the original ("type", "content") and the parser
  // context ("cx").
  mut ty : String
  mut content : String
  mut cx_state : State?
  mut cx_stream : Cursor?
  mut cx_marked : String?
  mut cx_style : String?
}

///|
#derive(Eq)
priv enum Tok {
  Base
  Str(UInt16)
  Comment
  Quasi
}

///|
priv struct Lexical {
  indented : Int32
  column : Int32
  ty : String
  prev : Lexical?
  info : String?
  mut align : Bool?
  mut pos : Int32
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
  block : Bool
}

///|
/// The parser combinators. They are compared by identity in the original,
/// so they are represented as data.
priv enum Comb {
  Statement
  Expression
  ExpressionNoComma
  ParenExpr
  MaybeExpression
  MaybeOperatorComma
  MaybeOperatorNoComma
  Quasi
  ContinueQuasi
  ArrowBody
  ArrowBodyNoComma
  MaybeTarget(Bool)
  Target
  TargetNoComma
  MaybeLabel
  Property
  ObjProp
  GetterSetter
  AfterProp
  CommaSep(Comb, String, String?)
  Proceed(Comb, String, String?)
  CommaSepElem(Comb, String)
  Block
  MaybeType
  MaybeTypeOrIn
  MaybeRetType
  IsKW
  TypeExpr
  MaybeReturnType
  TypeProps
  TypeProp
  QuasiType
  ContinueQuasiType
  TypeArg
  AfterType
  MaybeTypeArgs
  TypeParam
  MaybeTypeDefault
  VarDef
  Pattern
  PropPattern
  EltPattern
  MaybeAssign
  VarDefCont
  MaybeElse
  ForSpec
  ForSpec1
  ForSpec2
  FunctionDef
  FunctionDecl
  TypeName
  FunArg
  ClassExpression
  ClassName
  ClassNameAfter
  ClassBody
  ClassField
  AfterExport
  ExportField
  AfterImport
  ImportSpec
  MaybeMoreImports
  MaybeAs
  MaybeFrom
  ArrayLiteral
  EnumDef
  EnumMember
  MaybeCatchBinding
  Expect(String)
  PushLex(String, String?)
  PopLex
  PushContext
  PushBlockContext
  PopContext
}

///|
fn Comb::is_lex(self : Comb) -> Bool {
  self is (PushLex(_, _) | PopLex | PushContext | PushBlockContext | PopContext)
}

///|
pub struct State {
  priv conf : Conf
  priv mut tokenize : Tok
  priv mut last_type : String
  priv cc : Array[Comb]
  priv mut lexical : Lexical
  priv mut local_vars : Var?
  priv mut context : Ctx?
  priv mut indented : Int32
  priv mut fat_arrow_at : Int32?
}

///|
let keywords : Map[String, (String, String)] = {
  let a = ("keyword a", "keyword")
  let b = ("keyword b", "keyword")
  let c = ("keyword c", "keyword")
  let d = ("keyword d", "keyword")
  let kw = (t : String) => (t, "keyword")
  let operator = ("operator", "keyword")
  let atom = ("atom", "atom")
  {
    "if": kw("if"),
    "while": a,
    "with": a,
    "else": b,
    "do": b,
    "try": b,
    "finally": b,
    "return": d,
    "break": d,
    "continue": d,
    "new": kw("new"),
    "delete": c,
    "void": c,
    "throw": c,
    "debugger": kw("debugger"),
    "var": kw("var"),
    "const": kw("var"),
    "let": kw("var"),
    "function": kw("function"),
    "catch": kw("catch"),
    "for": kw("for"),
    "switch": kw("switch"),
    "case": kw("case"),
    "default": kw("default"),
    "in": operator,
    "typeof": operator,
    "instanceof": operator,
    "true": atom,
    "false": atom,
    "null": atom,
    "undefined": atom,
    "NaN": atom,
    "Infinity": atom,
    "this": kw("this"),
    "class": kw("class"),
    "super": kw("atom"),
    "yield": c,
    "export": kw("export"),
    "import": kw("import"),
    "extends": c,
    "await": c,
  }
}

// Parser

///|
let atomic_types : Array[String] = [
  "atom", "number", "variable", "string", "regexp", "this", "import", "jsonld-keyword",
]

///|
fn in_scope(st : State, varname : String) -> Bool {
  if !st.conf.track_scope {
    return false
  }
  let mut v = st.local_vars
  while v is Some(x) {
    if x.name == varname {
      return true
    }
    v = x.next
  }
  let mut cx = st.context
  while cx is Some(c) {
    let mut v = c.vars
    while v is Some(x) {
      if x.name == varname {
        return true
      }
      v = x.next
    }
    cx = c.prev
  }
  false
}

///|
fn parse_js(
  st : State,
  style : String?,
  ty : String,
  content : String,
  stream : Cursor,
) -> String? {
  let conf = st.conf
  // Communicate our context to the combinators.
  // Release the temporary state and cursor references after this call on RC backends.
  defer {
    conf.cx_state = None
    conf.cx_stream = None
  }
  conf.cx_state = Some(st)
  conf.cx_stream = Some(stream)
  conf.cx_marked = None
  conf.cx_style = style
  if st.lexical.align is None {
    st.lexical.align = Some(true)
  }
  while true {
    let combinator = match st.cc.pop() {
      Some(c) => c
      None => if conf.json_mode { Expression } else { Statement }
    }
    if run_comb(conf, combinator, ty, content) {
      while st.cc.length() > 0 && st.cc[st.cc.length() - 1].is_lex() {
        let c = st.cc.pop().unwrap()
        ignore(run_comb(conf, c, "", ""))
      }
      match conf.cx_marked {
        Some(m) => return Some(m)
        None => ()
      }
      if ty == "variable" && in_scope(st, content) {
        return Some("variable-2")
      }
      return style
    }
  }
  style
}

// Combinator utils

///|
fn cx(conf : Conf) -> State {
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
fn register_var(conf : Conf, varname : String) -> Unit {
  let st = cx(conf)
  conf.cx_marked = Some("def")
  if !conf.track_scope {
    return
  }
  match st.context {
    Some(context) =>
      if st.lexical.info == Some("var") && context.block {
        // FIXME function decls are also not block scoped
        match register_var_scoped(varname, st.context) {
          Some(nc) => {
            st.context = Some(nc)
            return
          }
          None => ()
        }
      } else if !in_list(varname, st.local_vars) {
        st.local_vars = Some({ name: varname, next: st.local_vars, })
        return
      }
    None => ()
  }
  // Fall through means this is global
}

///|
fn register_var_scoped(varname : String, context : Ctx?) -> Ctx? {
  match context {
    None => None
    Some(c) =>
      if c.block {
        match register_var_scoped(varname, c.prev) {
          None => None
          Some(inner) =>
            match c.prev {
              Some(p) if physical_equal(inner, p) => Some(c)
              _ => Some({ prev: Some(inner), vars: c.vars, block: true, })
            }
        }
      } else if in_list(varname, c.vars) {
        Some(c)
      } else {
        Some({
          prev: c.prev,
          vars: Some({ name: varname, next: c.vars, }),
          block: false,
        })
      }
  }
}

///|
fn is_modifier(name : String) -> Bool {
  name == "public" ||
  name == "private" ||
  name == "protected" ||
  name == "abstract" ||
  name == "readonly"
}

///|
let default_vars : Var = {
  name: "this",
  next: Some({ name: "arguments", next: None, }),
}

///|
/// Run a combinator. Returns true when the token was consumed ("cont").
fn run_comb(conf : Conf, c : Comb, ty : String, value : String) -> Bool {
  let is_ts = conf.is_ts
  match c {
    PushContext => {
      let st = cx(conf)
      st.context = Some({ prev: st.context, vars: st.local_vars, block: false, })
      st.local_vars = Some(default_vars)
      false
    }
    PushBlockContext => {
      let st = cx(conf)
      st.context = Some({ prev: st.context, vars: st.local_vars, block: true, })
      st.local_vars = None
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
      let mut indent = st.indented
      if st.lexical.ty == "stat" {
        indent = st.lexical.indented
      } else {
        let mut outer : Lexical? = Some(st.lexical)
        while outer is Some(o) && o.ty == ")" && o.align == Some(true) {
          indent = o.indented
          outer = o.prev
        }
      }
      st.lexical = {
        indented: indent,
        column: (conf.cx_stream.unwrap().column)(),
        ty: t,
        prev: Some(st.lexical),
        info,
        align: None,
        pos: 0,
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
      } else if wanted == ";" || ty == "}" || ty == ")" || ty == "]" {
        pass(conf, [])
      } else {
        cont(conf, [Expect(wanted)])
      }
    Statement => statement(conf, ty, value)
    MaybeCatchBinding =>
      if ty == "(" {
        cont(conf, [FunArg, Expect(")")])
      } else {
        false
      }
    Expression => expression_inner(conf, ty, value, false)
    ExpressionNoComma => expression_inner(conf, ty, value, true)
    ParenExpr =>
      if ty != "(" {
        pass(conf, [])
      } else {
        cont(conf, [PushLex(")", None), MaybeExpression, Expect(")"), PopLex])
      }
    MaybeExpression =>
      if ty.contains_any(chars=";})],") {
        pass(conf, [])
      } else {
        pass(conf, [Expression])
      }
    MaybeOperatorComma =>
      if ty == "," {
        cont(conf, [MaybeExpression])
      } else {
        maybe_operator(conf, ty, value, true)
      }
    MaybeOperatorNoComma => maybe_operator(conf, ty, value, false)
    Quasi =>
      if ty != "quasi" {
        pass(conf, [])
      } else if !value.has_suffix("${") {
        cont(conf, [Quasi])
      } else {
        cont(conf, [MaybeExpression, ContinueQuasi])
      }
    ContinueQuasi =>
      if ty == "}" {
        conf.cx_marked = Some("string-2")
        cx(conf).tokenize = Quasi
        cont(conf, [Quasi])
      } else {
        false
      }
    ArrowBody => {
      find_fat_arrow(conf.cx_stream.unwrap(), cx(conf))
      pass(conf, [if ty == "{" { Statement } else { Expression }])
    }
    ArrowBodyNoComma => {
      find_fat_arrow(conf.cx_stream.unwrap(), cx(conf))
      pass(conf, [if ty == "{" { Statement } else { ExpressionNoComma }])
    }
    MaybeTarget(no_comma) =>
      if ty == "." {
        cont(conf, [if no_comma { TargetNoComma } else { Target }])
      } else if ty == "variable" && is_ts {
        cont(conf, [
          MaybeTypeArgs,
          if no_comma {
            MaybeOperatorNoComma
          } else {
            MaybeOperatorComma
          },
        ])
      } else {
        pass(conf, [if no_comma { ExpressionNoComma } else { Expression }])
      }
    Target =>
      if value == "target" {
        conf.cx_marked = Some("keyword")
        cont(conf, [MaybeOperatorComma])
      } else {
        false
      }
    TargetNoComma =>
      if value == "target" {
        conf.cx_marked = Some("keyword")
        cont(conf, [MaybeOperatorNoComma])
      } else {
        false
      }
    MaybeLabel =>
      if ty == ":" {
        cont(conf, [PopLex, Statement])
      } else {
        pass(conf, [MaybeOperatorComma, Expect(";"), PopLex])
      }
    Property =>
      if ty == "variable" {
        conf.cx_marked = Some("property")
        cont(conf, [])
      } else {
        false
      }
    ObjProp => objprop(conf, ty, value)
    GetterSetter =>
      if ty != "variable" {
        pass(conf, [AfterProp])
      } else {
        conf.cx_marked = Some("property")
        cont(conf, [FunctionDef])
      }
    AfterProp =>
      if ty == ":" {
        cont(conf, [ExpressionNoComma])
      } else if ty == "(" {
        pass(conf, [FunctionDef])
      } else {
        false
      }
    CommaSep(what, end, _) =>
      if ty == end || value == end {
        cont(conf, [])
      } else {
        pass(conf, [
          what,
          Proceed(
            what,
            end,
            match c {
              CommaSep(_, _, s) => s
              _ => None
            },
          ),
        ])
      }
    Proceed(what, end, sep) => {
      let is_sep = match sep {
        Some(s) => s.contains(ty[:])
        None => ty == ","
      }
      if is_sep {
        let lex = cx(conf).lexical
        if lex.info == Some("call") {
          lex.pos = lex.pos + 1
        }
        return cont(conf, [CommaSepElem(what, end), Proceed(what, end, sep)])
      }
      if ty == end || value == end {
        return cont(conf, [])
      }
      match sep {
        Some(s) if s.contains(";") => return pass(conf, [what])
        _ => ()
      }
      cont(conf, [Expect(end)])
    }
    CommaSepElem(what, end) =>
      if ty == end || value == end {
        pass(conf, [])
      } else {
        pass(conf, [what])
      }
    Block =>
      if ty == "}" {
        cont(conf, [])
      } else {
        pass(conf, [Statement, Block])
      }
    MaybeType =>
      if is_ts {
        if ty == ":" {
          cont(conf, [TypeExpr])
        } else if value == "?" {
          cont(conf, [MaybeType])
        } else {
          false
        }
      } else {
        false
      }
    MaybeTypeOrIn =>
      if is_ts && (ty == ":" || value == "in") {
        cont(conf, [TypeExpr])
      } else {
        false
      }
    MaybeRetType =>
      if is_ts && ty == ":" {
        if conf.cx_stream.unwrap().is_after() {
          cont(conf, [Expression, IsKW, TypeExpr])
        } else {
          cont(conf, [TypeExpr])
        }
      } else {
        false
      }
    IsKW =>
      if value == "is" {
        conf.cx_marked = Some("keyword")
        cont(conf, [])
      } else {
        false
      }
    TypeExpr => typeexpr(conf, ty, value)
    MaybeReturnType => if ty == "=>" { cont(conf, [TypeExpr]) } else { false }
    TypeProps =>
      if ty.contains_any(chars="})]") {
        cont(conf, [])
      } else if ty == "," || ty == ";" {
        cont(conf, [TypeProps])
      } else {
        pass(conf, [TypeProp, TypeProps])
      }
    TypeProp =>
      if ty == "variable" || conf.cx_style == Some("keyword") {
        conf.cx_marked = Some("property")
        cont(conf, [TypeProp])
      } else if value == "?" || ty == "number" || ty == "string" {
        cont(conf, [TypeProp])
      } else if ty == ":" {
        cont(conf, [TypeExpr])
      } else if ty == "[" {
        cont(conf, [Expect("variable"), MaybeTypeOrIn, Expect("]"), TypeProp])
      } else if ty == "(" {
        pass(conf, [FunctionDecl, TypeProp])
      } else if !ty.contains_any(chars=";})],") {
        cont(conf, [])
      } else {
        false
      }
    QuasiType =>
      if ty != "quasi" {
        pass(conf, [])
      } else if !value.has_suffix("${") {
        cont(conf, [QuasiType])
      } else {
        cont(conf, [TypeExpr, ContinueQuasiType])
      }
    ContinueQuasiType =>
      if ty == "}" {
        conf.cx_marked = Some("string-2")
        cx(conf).tokenize = Quasi
        cont(conf, [QuasiType])
      } else {
        false
      }
    TypeArg =>
      if (ty == "variable" && conf.cx_stream.unwrap().typearg()) || value == "?" {
        cont(conf, [TypeArg])
      } else if ty == ":" {
        cont(conf, [TypeExpr])
      } else if ty == "spread" {
        cont(conf, [TypeArg])
      } else {
        pass(conf, [TypeExpr])
      }
    AfterType =>
      if value == "<" {
        cont(conf, [
          PushLex(">", None),
          CommaSep(TypeExpr, ">", None),
          PopLex,
          AfterType,
        ])
      } else if value == "|" || ty == "." || value == "&" {
        cont(conf, [TypeExpr])
      } else if ty == "[" {
        cont(conf, [TypeExpr, Expect("]"), AfterType])
      } else if value == "extends" || value == "implements" {
        conf.cx_marked = Some("keyword")
        cont(conf, [TypeExpr])
      } else if value == "?" {
        cont(conf, [TypeExpr, Expect(":"), TypeExpr])
      } else {
        false
      }
    MaybeTypeArgs =>
      if value == "<" {
        cont(conf, [
          PushLex(">", None),
          CommaSep(TypeExpr, ">", None),
          PopLex,
          AfterType,
        ])
      } else {
        false
      }
    TypeParam => pass(conf, [TypeExpr, MaybeTypeDefault])
    MaybeTypeDefault =>
      if value == "=" {
        cont(conf, [TypeExpr])
      } else {
        false
      }
    VarDef =>
      if value == "enum" {
        conf.cx_marked = Some("keyword")
        cont(conf, [EnumDef])
      } else {
        pass(conf, [Pattern, MaybeType, MaybeAssign, VarDefCont])
      }
    Pattern =>
      if is_ts && is_modifier(value) {
        conf.cx_marked = Some("keyword")
        cont(conf, [Pattern])
      } else if ty == "variable" {
        register_var(conf, value)
        cont(conf, [])
      } else if ty == "spread" {
        cont(conf, [Pattern])
      } else if ty == "[" {
        cont_comma_sep(conf, EltPattern, "]", None, [])
      } else if ty == "{" {
        cont_comma_sep(conf, PropPattern, "}", None, [])
      } else {
        false
      }
    PropPattern => {
      if ty == "variable" && !conf.cx_stream.unwrap().prop_colon() {
        register_var(conf, value)
        return cont(conf, [MaybeAssign])
      }
      if ty == "variable" {
        conf.cx_marked = Some("property")
      }
      if ty == "spread" {
        return cont(conf, [Pattern])
      }
      if ty == "}" {
        return pass(conf, [])
      }
      if ty == "[" {
        return cont(conf, [Expression, Expect("]"), Expect(":"), PropPattern])
      }
      cont(conf, [Expect(":"), Pattern, MaybeAssign])
    }
    EltPattern => pass(conf, [Pattern, MaybeAssign])
    MaybeAssign =>
      if value == "=" {
        cont(conf, [ExpressionNoComma])
      } else {
        false
      }
    VarDefCont => if ty == "," { cont(conf, [VarDef]) } else { false }
    MaybeElse =>
      if ty == "keyword b" && value == "else" {
        cont(conf, [PushLex("form", Some("else")), Statement, PopLex])
      } else {
        false
      }
    ForSpec =>
      if value == "await" {
        cont(conf, [ForSpec])
      } else if ty == "(" {
        cont(conf, [PushLex(")", None), ForSpec1, PopLex])
      } else {
        false
      }
    ForSpec1 =>
      if ty == "var" {
        cont(conf, [VarDef, ForSpec2])
      } else if ty == "variable" {
        cont(conf, [ForSpec2])
      } else {
        pass(conf, [ForSpec2])
      }
    ForSpec2 =>
      if ty == ")" {
        cont(conf, [])
      } else if ty == ";" {
        cont(conf, [ForSpec2])
      } else if value == "in" || value == "of" {
        conf.cx_marked = Some("keyword")
        cont(conf, [Expression, ForSpec2])
      } else {
        pass(conf, [Expression, ForSpec2])
      }
    FunctionDef =>
      if value == "*" {
        conf.cx_marked = Some("keyword")
        cont(conf, [FunctionDef])
      } else if ty == "variable" {
        register_var(conf, value)
        cont(conf, [FunctionDef])
      } else if ty == "(" {
        cont(conf, [
          PushContext,
          PushLex(")", None),
          CommaSep(FunArg, ")", None),
          PopLex,
          MaybeRetType,
          Statement,
          PopContext,
        ])
      } else if is_ts && value == "<" {
        cont(conf, [
          PushLex(">", None),
          CommaSep(TypeParam, ">", None),
          PopLex,
          FunctionDef,
        ])
      } else {
        false
      }
    FunctionDecl =>
      if value == "*" {
        conf.cx_marked = Some("keyword")
        cont(conf, [FunctionDecl])
      } else if ty == "variable" {
        register_var(conf, value)
        cont(conf, [FunctionDecl])
      } else if ty == "(" {
        cont(conf, [
          PushContext,
          PushLex(")", None),
          CommaSep(FunArg, ")", None),
          PopLex,
          MaybeRetType,
          PopContext,
        ])
      } else if is_ts && value == "<" {
        cont(conf, [
          PushLex(">", None),
          CommaSep(TypeParam, ">", None),
          PopLex,
          FunctionDecl,
        ])
      } else {
        false
      }
    TypeName =>
      if ty == "keyword" || ty == "variable" {
        conf.cx_marked = Some("type")
        cont(conf, [TypeName])
      } else if value == "<" {
        cont(conf, [PushLex(">", None), CommaSep(TypeParam, ">", None), PopLex])
      } else {
        false
      }
    FunArg => {
      if value == "@" {
        ignore(cont(conf, [Expression, FunArg]))
      }
      if ty == "spread" {
        cont(conf, [FunArg])
      } else if is_ts && is_modifier(value) {
        conf.cx_marked = Some("keyword")
        cont(conf, [FunArg])
      } else if is_ts && ty == "this" {
        cont(conf, [MaybeType, MaybeAssign])
      } else {
        pass(conf, [Pattern, MaybeType, MaybeAssign])
      }
    }
    ClassExpression =>
      // Class expressions may have an optional name.
      if ty == "variable" {
        run_comb(conf, ClassName, ty, value)
      } else {
        run_comb(conf, ClassNameAfter, ty, value)
      }
    ClassName =>
      if ty == "variable" {
        register_var(conf, value)
        cont(conf, [ClassNameAfter])
      } else {
        false
      }
    ClassNameAfter =>
      if value == "<" {
        cont(conf, [
          PushLex(">", None),
          CommaSep(TypeParam, ">", None),
          PopLex,
          ClassNameAfter,
        ])
      } else if value == "extends" ||
        value == "implements" ||
        (is_ts && ty == ",") {
        if value == "implements" {
          conf.cx_marked = Some("keyword")
        }
        cont(conf, [if is_ts { TypeExpr } else { Expression }, ClassNameAfter])
      } else if ty == "{" {
        cont(conf, [PushLex("}", None), ClassBody, PopLex])
      } else {
        false
      }
    ClassBody => class_body(conf, ty, value)
    ClassField => {
      if value == "!" || value == "?" {
        return cont(conf, [ClassField])
      }
      if ty == ":" {
        return cont(conf, [TypeExpr, MaybeAssign])
      }
      if value == "=" {
        return cont(conf, [ExpressionNoComma])
      }
      let is_interface = match cx(conf).lexical.prev {
        Some(p) => p.info == Some("interface")
        None => false
      }
      pass(conf, [if is_interface { FunctionDecl } else { FunctionDef }])
    }
    AfterExport =>
      if value == "*" {
        conf.cx_marked = Some("keyword")
        cont(conf, [MaybeFrom, Expect(";")])
      } else if value == "default" {
        conf.cx_marked = Some("keyword")
        cont(conf, [Expression, Expect(";")])
      } else if ty == "{" {
        cont(conf, [CommaSep(ExportField, "}", None), MaybeFrom, Expect(";")])
      } else {
        pass(conf, [Statement])
      }
    ExportField =>
      if value == "as" {
        conf.cx_marked = Some("keyword")
        cont(conf, [Expect("variable")])
      } else if ty == "variable" {
        pass(conf, [ExpressionNoComma, ExportField])
      } else {
        false
      }
    AfterImport =>
      if ty == "string" {
        cont(conf, [])
      } else if ty == "(" {
        pass(conf, [Expression])
      } else if ty == "." {
        pass(conf, [MaybeOperatorComma])
      } else {
        pass(conf, [ImportSpec, MaybeMoreImports, MaybeFrom])
      }
    ImportSpec => {
      if ty == "{" {
        return cont_comma_sep(conf, ImportSpec, "}", None, [])
      }
      if ty == "variable" {
        register_var(conf, value)
      }
      if value == "*" {
        conf.cx_marked = Some("keyword")
      }
      cont(conf, [MaybeAs])
    }
    MaybeMoreImports =>
      if ty == "," {
        cont(conf, [ImportSpec, MaybeMoreImports])
      } else {
        false
      }
    MaybeAs =>
      if value == "as" {
        conf.cx_marked = Some("keyword")
        cont(conf, [ImportSpec])
      } else {
        false
      }
    MaybeFrom =>
      if value == "from" {
        conf.cx_marked = Some("keyword")
        cont(conf, [Expression])
      } else {
        false
      }
    ArrayLiteral =>
      if ty == "]" {
        cont(conf, [])
      } else {
        pass(conf, [CommaSep(ExpressionNoComma, "]", None)])
      }
    EnumDef =>
      pass(conf, [
        PushLex("form", None),
        Pattern,
        Expect("{"),
        PushLex("}", None),
        CommaSep(EnumMember, "}", None),
        PopLex,
        PopLex,
      ])
    EnumMember => pass(conf, [Pattern, MaybeAssign])
  }
}

///|
fn cont_comma_sep(
  conf : Conf,
  what : Comb,
  end : String,
  info : String?,
  rest : Array[Comb],
) -> Bool {
  let cc = cx(conf).cc
  for r in rest {
    cc.push(r)
  }
  cont(conf, [PushLex(end, info), CommaSep(what, end, None), PopLex])
}

///|
fn statement(conf : Conf, ty : String, value : String) -> Bool {
  let is_ts = conf.is_ts
  let st = cx(conf)
  if ty == "var" {
    return cont(conf, [
      PushLex("vardef", Some(value)),
      VarDef,
      Expect(";"),
      PopLex,
    ])
  }
  if ty == "keyword a" {
    return cont(conf, [PushLex("form", None), ParenExpr, Statement, PopLex])
  }
  if ty == "keyword b" {
    return cont(conf, [PushLex("form", None), Statement, PopLex])
  }
  if ty == "keyword d" {
    return if conf.cx_stream.unwrap().blank() {
      cont(conf, [])
    } else {
      cont(conf, [PushLex("stat", None), MaybeExpression, Expect(";"), PopLex])
    }
  }
  if ty == "debugger" {
    return cont(conf, [Expect(";")])
  }
  if ty == "{" {
    return cont(conf, [
      PushLex("}", None),
      PushBlockContext,
      Block,
      PopLex,
      PopContext,
    ])
  }
  if ty == ";" {
    return cont(conf, [])
  }
  if ty == "if" {
    if st.lexical.info == Some("else") &&
      st.cc.length() > 0 &&
      st.cc[st.cc.length() - 1] is PopLex {
      let c = st.cc.pop().unwrap()
      ignore(run_comb(conf, c, "", ""))
    }
    return cont(conf, [
      PushLex("form", None),
      ParenExpr,
      Statement,
      PopLex,
      MaybeElse,
    ])
  }
  if ty == "function" {
    return cont(conf, [FunctionDef])
  }
  if ty == "for" {
    return cont(conf, [
      PushLex("form", None),
      PushBlockContext,
      ForSpec,
      Statement,
      PopContext,
      PopLex,
    ])
  }
  if ty == "class" || (is_ts && value == "interface") {
    conf.cx_marked = Some("keyword")
    return cont(conf, [
      PushLex("form", Some(if ty == "class" { ty } else { value })),
      ClassName,
      PopLex,
    ])
  }
  if ty == "variable" {
    if is_ts && value == "declare" {
      conf.cx_marked = Some("keyword")
      return cont(conf, [Statement])
    } else if is_ts &&
      (value == "module" || value == "enum" || value == "type") &&
      conf.cx_stream.unwrap().word_after() {
      conf.cx_marked = Some("keyword")
      if value == "enum" {
        return cont(conf, [EnumDef])
      } else if value == "type" {
        return cont(conf, [TypeName, Expect("operator"), TypeExpr, Expect(";")])
      } else {
        return cont(conf, [
          PushLex("form", None),
          Pattern,
          Expect("{"),
          PushLex("}", None),
          Block,
          PopLex,
          PopLex,
        ])
      }
    } else if is_ts && value == "namespace" {
      conf.cx_marked = Some("keyword")
      return cont(conf, [PushLex("form", None), Expression, Statement, PopLex])
    } else if is_ts && value == "abstract" {
      conf.cx_marked = Some("keyword")
      return cont(conf, [Statement])
    } else {
      return cont(conf, [PushLex("stat", None), MaybeLabel])
    }
  }
  if ty == "switch" {
    return cont(conf, [
      PushLex("form", None),
      ParenExpr,
      Expect("{"),
      PushLex("}", Some("switch")),
      PushBlockContext,
      Block,
      PopLex,
      PopLex,
      PopContext,
    ])
  }
  if ty == "case" {
    return cont(conf, [Expression, Expect(":")])
  }
  if ty == "default" {
    return cont(conf, [Expect(":")])
  }
  if ty == "catch" {
    return cont(conf, [
      PushLex("form", None),
      PushContext,
      MaybeCatchBinding,
      Statement,
      PopLex,
      PopContext,
    ])
  }
  if ty == "export" {
    return cont(conf, [PushLex("stat", None), AfterExport, PopLex])
  }
  if ty == "import" {
    return cont(conf, [PushLex("stat", None), AfterImport, PopLex])
  }
  if ty == "async" {
    return cont(conf, [Statement])
  }
  if value == "@" {
    return cont(conf, [Expression, Statement])
  }
  pass(conf, [PushLex("stat", None), Expression, Expect(";"), PopLex])
}

///|
fn expression_inner(
  conf : Conf,
  ty : String,
  value : String,
  no_comma : Bool,
) -> Bool {
  let is_ts = conf.is_ts
  let st = cx(conf)
  let stream = conf.cx_stream.unwrap()
  if st.fat_arrow_at == Some(stream.physical.start_offset() + stream.start) {
    let body = if no_comma { ArrowBodyNoComma } else { ArrowBody }
    if ty == "(" {
      return cont(conf, [
        PushContext,
        PushLex(")", None),
        CommaSep(FunArg, ")", None),
        PopLex,
        Expect("=>"),
        body,
        PopContext,
      ])
    } else if ty == "variable" {
      return pass(conf, [PushContext, Pattern, Expect("=>"), body, PopContext])
    }
  }
  let maybeop = if no_comma { MaybeOperatorNoComma } else { MaybeOperatorComma }
  if atomic_types.contains(ty) {
    return cont(conf, [maybeop])
  }
  if ty == "function" {
    return cont(conf, [FunctionDef, maybeop])
  }
  if ty == "class" || (is_ts && value == "interface") {
    conf.cx_marked = Some("keyword")
    return cont(conf, [PushLex("form", None), ClassExpression, PopLex])
  }
  if ty == "keyword c" || ty == "async" {
    return cont(conf, [if no_comma { ExpressionNoComma } else { Expression }])
  }
  if ty == "(" {
    return cont(conf, [
      PushLex(")", None),
      MaybeExpression,
      Expect(")"),
      PopLex,
      maybeop,
    ])
  }
  if ty == "operator" || ty == "spread" {
    return cont(conf, [if no_comma { ExpressionNoComma } else { Expression }])
  }
  if ty == "[" {
    return cont(conf, [PushLex("]", None), ArrayLiteral, PopLex, maybeop])
  }
  if ty == "{" {
    return cont_comma_sep(conf, ObjProp, "}", None, [maybeop])
  }
  if ty == "quasi" {
    return pass(conf, [Quasi, maybeop])
  }
  if ty == "new" {
    return cont(conf, [MaybeTarget(no_comma)])
  }
  cont(conf, [])
}

///|
/// `maybeoperatorNoComma`; `from_comma` is true when called from
/// `maybeoperatorComma` (where the original passes `noComma = false`).
fn maybe_operator(
  conf : Conf,
  ty : String,
  value : String,
  from_comma : Bool,
) -> Bool {
  let is_ts = conf.is_ts
  let me = if from_comma { MaybeOperatorComma } else { MaybeOperatorNoComma }
  let expr = if from_comma { Expression } else { ExpressionNoComma }
  if ty == "=>" {
    return cont(conf, [PushContext, ArrowBody, PopContext])
  }
  if ty == "operator" {
    if (value.contains("++") || value.contains("--")) || (is_ts && value == "!") {
      return cont(conf, [me])
    }
    if is_ts && value == "<" && conf.cx_stream.unwrap().ts_type_args() {
      return cont(conf, [
        PushLex(">", None),
        CommaSep(TypeExpr, ">", None),
        PopLex,
        me,
      ])
    }
    if value == "?" {
      return cont(conf, [Expression, Expect(":"), expr])
    }
    return cont(conf, [expr])
  }
  if ty == "quasi" {
    return pass(conf, [Quasi, me])
  }
  if ty == ";" {
    return false
  }
  if ty == "(" {
    return cont_comma_sep(conf, ExpressionNoComma, ")", Some("call"), [me])
  }
  if ty == "." {
    return cont(conf, [Property, me])
  }
  if ty == "[" {
    return cont(conf, [
      PushLex("]", None),
      MaybeExpression,
      Expect("]"),
      PopLex,
      me,
    ])
  }
  if is_ts && value == "as" {
    conf.cx_marked = Some("keyword")
    return cont(conf, [TypeExpr, me])
  }
  if ty == "regexp" {
    let st = cx(conf)
    st.last_type = "operator"
    conf.cx_marked = Some("operator")
    let stream = conf.cx_stream.unwrap()
    stream.pos = stream.start + 1
    return cont(conf, [expr])
  }
  false
}

///|
fn objprop(conf : Conf, ty : String, value : String) -> Bool {
  let is_ts = conf.is_ts
  if ty == "async" {
    conf.cx_marked = Some("property")
    cont(conf, [ObjProp])
  } else if ty == "variable" || conf.cx_style == Some("keyword") {
    conf.cx_marked = Some("property")
    if value == "get" || value == "set" {
      return cont(conf, [GetterSetter])
    }
    // Work around fat-arrow-detection complication for detecting typescript
    // typed arrow params
    let st = cx(conf)
    let stream = conf.cx_stream.unwrap()
    if is_ts &&
      st.fat_arrow_at == Some(stream.physical.start_offset() + stream.start) {
      match stream.colon_after() {
        Some(end) =>
          st.fat_arrow_at = Some(stream.physical.start_offset() + end)
        None => ()
      }
    }
    cont(conf, [AfterProp])
  } else if ty == "number" || ty == "string" {
    conf.cx_marked = Some(
      if conf.jsonld_mode {
        "property"
      } else {
        conf.cx_style.unwrap_or("null") + " property"
      },
    )
    cont(conf, [AfterProp])
  } else if ty == "jsonld-keyword" {
    cont(conf, [AfterProp])
  } else if is_ts && is_modifier(value) {
    conf.cx_marked = Some("keyword")
    cont(conf, [ObjProp])
  } else if ty == "[" {
    cont(conf, [Expression, MaybeType, Expect("]"), AfterProp])
  } else if ty == "spread" {
    cont(conf, [ExpressionNoComma, AfterProp])
  } else if value == "*" {
    conf.cx_marked = Some("keyword")
    cont(conf, [ObjProp])
  } else if ty == ":" {
    pass(conf, [AfterProp])
  } else {
    false
  }
}

///|
fn typeexpr(conf : Conf, ty : String, value : String) -> Bool {
  if value == "keyof" ||
    value == "typeof" ||
    value == "infer" ||
    value == "readonly" {
    conf.cx_marked = Some("keyword")
    return cont(conf, [
      if value == "typeof" {
        ExpressionNoComma
      } else {
        TypeExpr
      },
    ])
  }
  if ty == "variable" || value == "void" {
    conf.cx_marked = Some("type")
    return cont(conf, [AfterType])
  }
  if value == "|" || value == "&" {
    return cont(conf, [TypeExpr])
  }
  if ty == "string" || ty == "number" || ty == "atom" {
    return cont(conf, [AfterType])
  }
  if ty == "[" {
    return cont(conf, [
      PushLex("]", None),
      CommaSep(TypeExpr, "]", Some(",")),
      PopLex,
      AfterType,
    ])
  }
  if ty == "{" {
    return cont(conf, [PushLex("}", None), TypeProps, PopLex, AfterType])
  }
  if ty == "(" {
    return cont(conf, [CommaSep(TypeArg, ")", None), MaybeReturnType, AfterType])
  }
  if ty == "<" {
    return cont(conf, [CommaSep(TypeExpr, ">", None), TypeExpr])
  }
  if ty == "quasi" {
    return pass(conf, [QuasiType, AfterType])
  }
  false
}

///|
fn class_body(conf : Conf, ty : String, value : String) -> Bool {
  let is_ts = conf.is_ts
  if ty == "async" ||
    (
      ty == "variable" &&
      (
        value == "static" ||
        value == "get" ||
        value == "set" ||
        (is_ts && is_modifier(value))
      ) &&
      conf.cx_stream.unwrap().class_member()
    ) {
    conf.cx_marked = Some("keyword")
    return cont(conf, [ClassBody])
  }
  if ty == "variable" || conf.cx_style == Some("keyword") {
    conf.cx_marked = Some("property")
    return cont(conf, [ClassField, ClassBody])
  }
  if ty == "number" || ty == "string" {
    return cont(conf, [ClassField, ClassBody])
  }
  if ty == "[" {
    return cont(conf, [
      Expression,
      MaybeType,
      Expect("]"),
      ClassField,
      ClassBody,
    ])
  }
  if value == "*" {
    conf.cx_marked = Some("keyword")
    return cont(conf, [ClassBody])
  }
  if is_ts && ty == "(" {
    return pass(conf, [FunctionDecl, ClassBody])
  }
  if ty == ";" || ty == "," {
    return cont(conf, [ClassBody])
  }
  if ty == "}" {
    return cont(conf, [])
  }
  if value == "@" {
    return cont(conf, [Expression, ClassBody])
  }
  false
}
