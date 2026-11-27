// JavaScript / JSON / TypeScript mode (port of mode/javascript/javascript.js).

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent : Int32?
  jsonld_mode : Bool
  json_mode : Bool
  track_scope : Bool
  is_ts : Bool
  word_re : @js.RegExp
  double_indent_switch : Bool
  // Scratch variables of the original ("type", "content") and the parser
  // context ("cx").
  mut ty : String
  mut content : String
  mut cx_state : JsState?
  mut cx_stream : @mode.StringStream?
  mut cx_marked : String?
  mut cx_style : String?
}

///|
#derive(Eq)
priv enum Tok {
  Base
  Str(String)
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
priv struct JsState {
  conf : Conf
  mut tokenize : Tok
  mut last_type : String
  cc : Array[Comb]
  mut lexical : Lexical
  mut local_vars : Var?
  mut context : Ctx?
  mut indented : Int32
  mut fat_arrow_at : Int32?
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

///|
let is_operator_char : @js.RegExp = re("[+\\-*&%=<>!?|~^@]")

///|
let is_jsonld_keyword : @js.RegExp = re(
  "^@(context|id|value|language|type|container|list|set|reverse|index|base|vocab|graph)\\\"",
)

///|
fn read_regexp(stream : @mode.StringStream) -> Unit {
  let mut escaped = false
  let mut in_set = false
  while stream.next() is Some(next) {
    if !escaped {
      if next == "/" && !in_set {
        return
      }
      if next == "[" {
        in_set = true
      } else if in_set && next == "]" {
        in_set = false
      }
    }
    escaped = !escaped && next == "\\"
  }
}

///|
fn ret(st : JsState, tp : String, style? : String, cont? : String) -> String? {
  st.conf.ty = tp
  st.conf.content = cont.unwrap_or("")
  style
}

///|
let number_after_dot_re : @js.RegExp = re("^\\d[\\d_]*(?:[eE][+\\-]?[\\d_]+)?")

///|
let punct_re : @js.RegExp = re("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let radix_re : @js.RegExp = re("^(?:x[\\dA-Fa-f_]+|o[0-7_]+|b[01_]+)n?")

///|
let digit_re : @js.RegExp = re("\\d")

///|
let number_re : @js.RegExp = re(
  "^[\\d_]*(?:n|(?:\\.[\\d_]*)?(?:[eE][+\\-]?[\\d_]+)?)?",
)

///|
let regexp_flags_re : @js.RegExp = re("^\\b(([gimyus])(?![gimyus]*\\2))+\\b")

///|
let non_space_re : @js.RegExp = re("\\S")

///|
let double_op_re : @js.RegExp = re("[<>*+\\-|&?]")

///|
let async_re : @js.RegExp = re(
  "^(\\s|\\/\\*([^*]|\\*(?!\\/))*?\\*\\/)*[\\[\\(\\w]",
)

///|
fn token_base(stream : @mode.StringStream, st : JsState) -> String? {
  let conf = st.conf
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    st.tokenize = Str(ch)
    run_tokenizer(stream, st)
  } else if ch == "." && stream.matches(number_after_dot_re) {
    ret(st, "number", style="number")
  } else if ch == "." && stream.match_str("..") {
    ret(st, "spread", style="meta")
  } else if punct_re.matches(ch) {
    ret(st, ch)
  } else if ch == "=" && stream.eat(">") is Some(_) {
    ret(st, "=>", style="operator")
  } else if ch == "0" && stream.matches(radix_re) {
    ret(st, "number", style="number")
  } else if digit_re.matches(ch) {
    ignore(stream.match_re(number_re))
    ret(st, "number", style="number")
  } else if ch == "/" {
    if stream.eat("*") is Some(_) {
      st.tokenize = Comment
      token_comment(stream, st)
    } else if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      ret(st, "comment", style="comment")
    } else if expression_allowed(stream, st, 1) {
      read_regexp(stream)
      ignore(stream.match_re(regexp_flags_re))
      ret(st, "regexp", style="string-2")
    } else {
      ignore(stream.eat("="))
      ret(st, "operator", style="operator", cont=stream.current())
    }
  } else if ch == "`" {
    st.tokenize = Quasi
    token_quasi(stream, st)
  } else if ch == "#" && stream.peek() == Some("!") {
    stream.skip_to_end()
    ret(st, "meta", style="meta")
  } else if ch == "#" && stream.eat_while_re(conf.word_re) {
    ret(st, "variable", style="property")
  } else if (ch == "<" && stream.match_str("!--")) ||
    (
      ch == "-" &&
      stream.match_str("->") &&
      !non_space_re.matches(@js.str_slice(stream.string, 0, stream.start))
    ) {
    stream.skip_to_end()
    ret(st, "comment", style="comment")
  } else if is_operator_char.matches(ch) {
    if ch != ">" || st.lexical.ty != ">" {
      if stream.eat("=") is Some(_) {
        if ch == "!" || ch == "=" {
          ignore(stream.eat("="))
        }
      } else if double_op_re.matches(ch) {
        ignore(stream.eat(ch))
        if ch == ">" {
          ignore(stream.eat(ch))
        }
      }
    }
    if ch == "?" && stream.eat(".") is Some(_) {
      return ret(st, ".")
    }
    ret(st, "operator", style="operator", cont=stream.current())
  } else if conf.word_re.matches(ch) {
    ignore(stream.eat_while_re(conf.word_re))
    let word = stream.current()
    if st.last_type != "." {
      match keywords.get(word) {
        Some((ty, style)) => return ret(st, ty, style~, cont=word)
        None => ()
      }
      if word == "async" && stream.matches(async_re, consume=false) {
        return ret(st, "async", style="keyword", cont=word)
      }
    }
    ret(st, "variable", style="variable", cont=word)
  } else {
    // No token type recognized: like the original, the previous type and
    // content are kept.
    None
  }
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  st : JsState,
) -> String? {
  let mut escaped = false
  if st.conf.jsonld_mode &&
    stream.peek() == Some("@") &&
    stream.matches(is_jsonld_keyword) {
    st.tokenize = Base
    return ret(st, "jsonld-keyword", style="meta")
  }
  while stream.next() is Some(next) {
    if next == quote && !escaped {
      break
    }
    escaped = !escaped && next == "\\"
  }
  if !escaped {
    st.tokenize = Base
  }
  ret(st, "string", style="string")
}

///|
fn token_comment(stream : @mode.StringStream, st : JsState) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if ch == "/" && maybe_end {
      st.tokenize = Base
      break
    }
    maybe_end = ch == "*"
  }
  ret(st, "comment", style="comment")
}

///|
fn token_quasi(stream : @mode.StringStream, st : JsState) -> String? {
  let mut escaped = false
  while stream.next() is Some(next) {
    if !escaped && (next == "`" || (next == "$" && stream.eat("{") is Some(_))) {
      st.tokenize = Base
      break
    }
    escaped = !escaped && next == "\\"
  }
  ret(st, "quasi", style="string-2", cont=stream.current())
}

///|
fn run_tokenizer(stream : @mode.StringStream, st : JsState) -> String? {
  match st.tokenize {
    Base => token_base(stream, st)
    Str(q) => token_string(q, stream, st)
    Comment => token_comment(stream, st)
    Quasi => token_quasi(stream, st)
  }
}

///|
let brackets : String = "([{}])"

///|
let ts_return_type_re : @js.RegExp = re(
  ":\\s*(?:\\w+(?:<[^>]*>|\\[\\])?|\\{[^}]*\\})\\s*$",
)

///|
let quote_chars_re : @js.RegExp = re("[\\\"'\\/`]")

///|
/// A crude lookahead trick to notice that we're parsing the argument
/// patterns for a fat-arrow function before we actually hit the arrow.
fn find_fat_arrow(stream : @mode.StringStream, st : JsState) -> Unit {
  if st.fat_arrow_at is Some(_) {
    st.fat_arrow_at = None
  }
  let s = stream.string
  let mut arrow = @js.str_index_of(s, "=>", stream.start)
  if arrow < 0 {
    return
  }
  if st.conf.is_ts {
    // Try to skip TypeScript return type declarations after the arguments
    match ts_return_type_re.exec(@js.str_slice(s, stream.start, arrow)) {
      Some(m) => arrow = m.index
      None => ()
    }
  }
  let mut depth = 0
  let mut saw_something = false
  let mut pos = arrow - 1
  while pos >= 0 {
    let ch = @js.str_char_at(s, pos)
    let bracket = @js.str_index_of(brackets, ch, 0)
    if bracket >= 0 && bracket < 3 {
      if depth == 0 {
        pos += 1
        break
      }
      depth -= 1
      if depth == 0 {
        if ch == "(" {
          saw_something = true
        }
        break
      }
    } else if bracket >= 3 && bracket < 6 {
      depth += 1
    } else if st.conf.word_re.matches(ch) {
      saw_something = true
    } else if quote_chars_re.matches(ch) {
      while true {
        if pos == 0 {
          return
        }
        let next = @js.str_char_at(s, pos - 1)
        if next == ch && @js.str_char_at(s, pos - 2) != "\\" {
          pos -= 1
          break
        }
        pos -= 1
      }
    } else if saw_something && depth == 0 {
      pos += 1
      break
    }
    pos -= 1
  }
  if saw_something && depth == 0 {
    st.fat_arrow_at = Some(if pos < 0 { 0 } else { pos })
  }
}

// Parser

///|
let atomic_types : Array[String] = [
  "atom", "number", "variable", "string", "regexp", "this", "import", "jsonld-keyword",
]

///|
fn in_scope(st : JsState, varname : String) -> Bool {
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
  st : JsState,
  style : String?,
  ty : String,
  content : String,
  stream : @mode.StringStream,
) -> String? {
  let conf = st.conf
  // Communicate our context to the combinators.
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
fn cx(conf : Conf) -> JsState {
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
let blank_re : @js.RegExp = re("^\\s*$")

///|
let word_after_re : @js.RegExp = re("^\\s*\\w")

///|
let inc_dec_re : @js.RegExp = re("\\+\\+|--")

///|
let ts_type_args_re : @js.RegExp = re("^([^<>]|<[^<>]*>)*>\\s*\\(")

///|
let closing_re : @js.RegExp = re("[;\\}\\)\\],]")

///|
let closing3_re : @js.RegExp = re("[\\}\\)\\]]")

///|
let colon_after_re : @js.RegExp = re("^\\s*:\\s*")

///|
let is_after_re : @js.RegExp = re("^\\s*\\w+\\s+is\\b")

///|
let typearg_re : @js.RegExp = re("^\\s*[?:]")

///|
let prop_colon_re : @js.RegExp = re("^\\s*:")

///|
let class_member_re : @js.RegExp = re("^\\s+#?[\\w$\\xa1-\\uffff]")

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
        column: conf.cx_stream.unwrap().column(),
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
      if closing_re.matches(ty) {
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
      } else if @js.str_slice(value, value.length() - 2, value.length()) != "${" {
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
        Some(s) => @js.str_index_of(s, ty, 0) > -1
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
        Some(s) if @js.str_index_of(s, ";", 0) > -1 => return pass(conf, [what])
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
        if conf.cx_stream.unwrap().matches(is_after_re, consume=false) {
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
      if closing3_re.matches(ty) {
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
      } else if !closing_re.matches(ty) {
        cont(conf, [])
      } else {
        false
      }
    QuasiType =>
      if ty != "quasi" {
        pass(conf, [])
      } else if @js.str_slice(value, value.length() - 2, value.length()) != "${" {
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
      if (
          ty == "variable" &&
          conf.cx_stream.unwrap().matches(typearg_re, consume=false)
        ) ||
        value == "?" {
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
      if ty == "variable" &&
        !conf.cx_stream.unwrap().matches(prop_colon_re, consume=false) {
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
    return if conf.cx_stream.unwrap().matches(blank_re, consume=false) {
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
      conf.cx_stream.unwrap().matches(word_after_re, consume=false) {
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
  if st.fat_arrow_at == Some(stream.start) {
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
    if inc_dec_re.matches(value) || (is_ts && value == "!") {
      return cont(conf, [me])
    }
    if is_ts &&
      value == "<" &&
      conf.cx_stream.unwrap().matches(ts_type_args_re, consume=false) {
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
    stream.back_up(stream.pos - stream.start - 1)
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
    if is_ts && st.fat_arrow_at == Some(stream.start) {
      match stream.match_re(colon_after_re, consume=false) {
        Some(m) => st.fat_arrow_at = Some(stream.pos + m.text().length())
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
      conf.cx_stream.unwrap().matches(class_member_re, consume=false)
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

///|
let comma_dot_re : @js.RegExp = re("[,.]")

///|
fn is_continued_statement(st : JsState, text_after : String) -> Bool {
  st.last_type == "operator" ||
  st.last_type == "," ||
  is_operator_char.matches(@js.str_char_at(text_after, 0)) ||
  comma_dot_re.matches(@js.str_char_at(text_after, 0))
}

///|
let expr_allowed_re : @js.RegExp = re(
  "^(?:operator|sof|keyword [bcd]|case|new|export|default|spread|[\\[{}\\(,;:]|=>)$",
)

///|
let brace_end_re : @js.RegExp = re("\\{\\s*$")

///|
fn expression_allowed(
  stream : @mode.StringStream,
  st : JsState,
  back_up : Int32,
) -> Bool {
  (st.tokenize == Base && expr_allowed_re.matches(st.last_type)) ||
  (
    st.last_type == "quasi" &&
    brace_end_re.matches(@js.str_slice(stream.string, 0, stream.pos - back_up))
  )
}

// Interface

///|
impl @mode.ModeState for JsState with fn copy(self) {
  // Like the default copyState: arrays are copied, other values shared.
  { ..self, cc: self.cc.copy(), }
}

///|
impl @mode.ModeState for JsState with fn token(self, stream) {
  let conf = self.conf
  if stream.sol() {
    if self.lexical.align is None {
      self.lexical.align = Some(false)
    }
    self.indented = stream.indentation()
    find_fat_arrow(stream, self)
  }
  if self.tokenize != Comment && stream.eat_space() {
    return None
  }
  let style = run_tokenizer(stream, self)
  if conf.ty == "comment" {
    return style
  }
  self.last_type = if conf.ty == "operator" &&
    (conf.content == "++" || conf.content == "--") {
    "incdec"
  } else {
    conf.ty
  }
  parse_js(self, style, conf.ty, conf.content, stream)
}

///|
let else_re : @js.RegExp = re("^\\s*else\\b")

///|
let op_start_re : @js.RegExp = re("^[,\\.=+\\-*:?[\\(]")

///|
let case_default_re : @js.RegExp = re("^(?:case|default)\\b")

///|
impl @mode.ModeState for JsState with fn indent(self, text_after, _) {
  let conf = self.conf
  if self.tokenize == Comment || self.tokenize == Quasi {
    return None
  }
  if self.tokenize != Base {
    return Some(0)
  }
  let first_char = @js.str_char_at(text_after, 0)
  let mut lexical = self.lexical
  // Kludge to prevent 'maybelse' from blocking lexical scope pops
  if !else_re.matches(text_after) {
    for i = self.cc.length() - 1; i >= 0; i = i - 1 {
      let c = self.cc[i]
      if c is PopLex {
        match lexical.prev {
          Some(p) => lexical = p
          None => ()
        }
      } else if !(c is MaybeElse) && !(c is PopContext) {
        break
      }
    }
  }
  while (lexical.ty == "stat" || lexical.ty == "form") &&
        (
          first_char == "}" ||
          (
            (match self.cc.last() {
              Some(MaybeOperatorComma | MaybeOperatorNoComma) => true
              _ => false
            }) &&
            !op_start_re.matches(text_after)
          )
        ) {
    match lexical.prev {
      Some(p) => lexical = p
      None => break
    }
  }
  if conf.statement_indent is Some(_) && lexical.ty == ")" {
    match lexical.prev {
      Some(p) if p.ty == "stat" => lexical = p
      _ => ()
    }
  }
  let ty = lexical.ty
  let closing = first_char == ty
  let iu = conf.indent_unit
  Some(
    if ty == "vardef" {
      lexical.indented +
      (if self.last_type == "operator" || self.last_type == "," {
        lexical.info.unwrap_or("").length() + 1
      } else {
        0
      })
    } else if ty == "form" && first_char == "{" {
      lexical.indented
    } else if ty == "form" {
      lexical.indented + iu
    } else if ty == "stat" {
      lexical.indented +
      (if is_continued_statement(self, text_after) {
        conf.statement_indent.unwrap_or(iu)
      } else {
        0
      })
    } else if lexical.info == Some("switch") &&
      !closing &&
      conf.double_indent_switch {
      lexical.indented +
      (if case_default_re.matches(text_after) { iu } else { 2 * iu })
    } else if lexical.align == Some(true) {
      lexical.column + (if closing { 0 } else { 1 })
    } else {
      lexical.indented + (if closing { 0 } else { iu })
    },
  )
}

///|
impl @mode.ModeState for JsState with fn get(self, key) {
  match key {
    "lastType" => Json::string(self.last_type)
    "indented" => Json::number(self.indented.to_double())
    "tokenizeIsBase" => Json::boolean(self.tokenize == Base)
    "lexical" => lexical_json(self.lexical)
    // The scope chain (names only), read by the javascript hint addon.
    "localVars" => var_names_json(self.local_vars)
    "contextVars" => {
      let out = []
      let mut c = self.context
      while c is Some(cx) {
        out.push(var_names_json(cx.vars))
        c = cx.prev
      }
      Json::array(out)
    }
    // Side-effecting accessor backing the mode's `skipExpression` helper.
    "skipExpression" => {
      ignore(
        parse_js(
          self,
          Some("atom"),
          "atom",
          "true",
          @mode.StringStream::new("", tab_size=2),
        ),
      )
      Json::null()
    }
    _ => Json::null()
  }
}

///|
fn var_names_json(v : Var?) -> Json {
  let out = []
  let mut v = v
  while v is Some(x) {
    out.push(Json::string(x.name))
    v = x.next
  }
  Json::array(out)
}

///|
fn lexical_json(l : Lexical) -> Json {
  let o : Json = {
    "indented": Json::number(l.indented.to_double()),
    "column": Json::number(l.column.to_double()),
    "type": Json::string(l.ty),
    "info": match l.info {
      Some(i) => Json::string(i)
      None => Json::null()
    },
    "prev": match l.prev {
      Some(p) => lexical_json(p)
      None => Json::null()
    },
  }
  // The argument position in call contexts (unset in the original until the
  // first comma), read by the tern addon.
  match o {
    Object(m) if l.pos > 0 => m["pos"] = Json::number(l.pos.to_double())
    _ => ()
  }
  o
}

///|
/// Create a JavaScript mode. Options: `json`, `jsonld`, `typescript`,
/// `statementIndent`, `trackScope`, `doubleIndentSwitch`, `wordCharacters`
/// (a regexp source).
pub fn javascript_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let jsonld = spec.get_bool("jsonld")
  let json = spec.get_bool("json") || jsonld
  let conf : Conf = {
    indent_unit: config.indent_unit,
    statement_indent: spec.get_int("statementIndent"),
    jsonld_mode: jsonld,
    json_mode: json,
    track_scope: spec.get_bool("trackScope", default=true),
    is_ts: spec.get_bool("typescript"),
    word_re: match spec.get_string("wordCharacters") {
      Some(s) => re(s)
      None => re("[\\w$\\xa1-\\uffff]")
    },
    double_indent_switch: spec.get_bool("doubleIndentSwitch", default=true),
    ty: "",
    content: "",
    cx_state: None,
    cx_stream: None,
    cx_marked: None,
    cx_style: None,
  }
  let m = @mode.Mode::new(
    "javascript",
    base => {
      let st : JsState = {
        conf,
        tokenize: Base,
        last_type: "sof",
        cc: [],
        lexical: {
          indented: base - conf.indent_unit,
          column: 0,
          ty: "block",
          prev: None,
          info: None,
          align: Some(false),
          pos: 0,
        },
        local_vars: None,
        context: None,
        indented: base,
        fat_arrow_at: None,
      }
      st
    },
    has_indent=true,
    electric_input=re("^\\s*(?:case .*?:|default:|\\{|\\})$"),
    block_comment_start?=if json { None } else { Some("/*") },
    block_comment_end?=if json { None } else { Some("*/") },
    block_comment_continue?=if json { None } else { Some(" * ") },
    line_comment?=if json { None } else { Some("//") },
    helper_type=if json { "json" } else { "javascript" },
    props={
      "fold": Json::string("brace"),
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "jsonldMode": Json::boolean(jsonld),
      "jsonMode": Json::boolean(json),
    },
  )
  m.funcs["skipExpression"] = st => st.get("skipExpression")
  m.stream_funcs["expressionAllowed"] = (stream, st) => {
    Json::boolean(
      (
        st.get("tokenizeIsBase") is True &&
        (match st.get("lastType") {
          String(t) => expr_allowed_re.matches(t)
          _ => false
        })
      ) ||
      (
        st.get("lastType") == Json::string("quasi") &&
        brace_end_re.matches(@js.str_slice(stream.string, 0, stream.pos))
      ),
    )
  }
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("javascript", javascript_mode)
  @mode.register_helper("wordChars", "javascript", re("[\\w$]").to_jsval())
  for
    mime in [
      "text/javascript", "text/ecmascript", "application/javascript", "application/x-javascript",
      "application/ecmascript",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("javascript"))
  }
  for
    mime in [
      "application/json", "application/x-json", "application/manifest+json",
    ] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "json": true }),
    )
  }
  @mode.define_mime(
    "application/ld+json",
    @mode.ModeSpec::new("javascript", options={ "jsonld": true }),
  )
  for mime in ["text/typescript", "application/typescript"] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "typescript": true }),
    )
  }
}

///|
fn init {
  register()
}
