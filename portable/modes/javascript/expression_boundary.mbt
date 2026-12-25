///|
/// Incremental boundary of an embedded JavaScript assignment value. Feed the
/// tokens accepted by the JavaScript highlighter, starting with the host's
/// assignment operator. A trailing comma can separate the next attribute.
struct ExpressionBoundary {
  parser : State
  cursor : Cursor
  mut phase : BoundaryPhase
  mut quote : UInt16?
  mut block_comment : Bool
  mut complete : Bool
}

///|
priv enum BoundaryPhase {
  Assignment
  Value
  Separator
  Invalid
}

///|
#alias(new, pending_deprecated="Use `ExpressionBoundary(...)` instead")
pub fn ExpressionBoundary::ExpressionBoundary() -> ExpressionBoundary {
  let parser = State::new(track_scope=false)
  // The end marker keeps the tolerant editor parser inside this expression.
  // Without it a stray token would start a new top-level statement.
  parser.cc.push(Expect(""))
  parser.cc.push(ExpressionNoComma)
  {
    parser,
    cursor: Cursor::empty(),
    phase: Assignment,
    quote: None,
    block_comment: false,
    complete: false,
  }
}

///|
/// Fork an attribute at the same token, as when copying an editor mode state.
pub fn ExpressionBoundary::copy(
  self : ExpressionBoundary,
) -> ExpressionBoundary {
  {
    ..self,
    parser: { ..self.parser, cc: self.parser.cc.copy(), },
    cursor: Cursor::empty(),
  }
}

///|
/// Whether the accepted prefix can end before the next attribute name.
pub fn ExpressionBoundary::can_end(self : ExpressionBoundary) -> Bool {
  self.complete && self.quote is None && !self.block_comment
}

///|
/// A quote at the end of this token must be distinct from its opening quote.
fn closes_quote(text : StringView, quote : UInt16, opening : Bool) -> Bool {
  let end = text.length() - 1
  guard end >= (if opening { 1 } else { 0 }) && text[end] == quote else {
    return false
  }
  let mut i = end
  while i > 0 && text[i - 1] == '\\' {
    i -= 1
  }
  (end - i) % 2 == 0
}

///|
/// The lexer accepts unfinished regexps while typing. A complete literal
/// needs its unescaped closing slash outside a character class.
fn complete_regexp(text : StringView) -> Bool {
  let mut in_class = false
  let mut escaped = false
  for i in 1..<text.length() {
    let c = text[i]
    if !escaped {
      match c {
        '[' => in_class = true
        ']' => in_class = false
        '/' if !in_class => return true
        _ => ()
      }
    }
    escaped = !escaped && c == '\\'
  }
  false
}

///|
/// Feed one accepted raw JavaScript token. Whitespace and comments preserve
/// the pending grammar. The tracker retains neither token text nor its line.
pub fn ExpressionBoundary::push(
  self : ExpressionBoundary,
  token : StringView,
  style : String?,
) -> Unit {
  guard !token.is_empty() && !(self.phase is Invalid) else { return }
  let c = token[0]
  if self.quote is Some(q) {
    if closes_quote(token, q, false) {
      self.quote = None
    }
    return
  }
  if self.block_comment || style == Some("comment") {
    if self.block_comment || token.has_prefix("/*") {
      self.block_comment = !token.has_suffix("*/") ||
        (token.length() < 4 && token.has_prefix("/*"))
    }
    return
  }
  if @tokenizer.is_space(c) {
    return
  }
  match self.phase {
    Assignment => {
      self.phase = if token == "=" || token == "!=" { Value } else { Invalid }
      return
    }
    Separator => {
      self.phase = Invalid
      self.complete = false
      return
    }
    Invalid => return
    Value => ()
  }
  if (token == "," || token == ";") && self.complete {
    self.phase = Separator
    return
  }
  // Parse the highlighter's actual token, keeping only distinctions used by
  // its expression combinators. Scope tracking and copied identifier text are
  // unnecessary for a boundary query.
  // A generator's star is highlighted as a keyword after the lexer emits it
  // as an operator. Feed the expression parser its lexical category.
  let style = if token == "*" && style == Some("keyword") {
    Some("operator")
  } else {
    style
  }
  let (ty, content) = match style {
    Some("string" | "string property") => {
      if c is ('\'' | '"') && !closes_quote(token, c, true) {
        self.quote = Some(c)
      }
      ("string", "")
    }
    Some("string-2") if c == '/' && !(self.parser.tokenize is Quasi) => {
      if !complete_regexp(token) {
        self.phase = Invalid
        self.complete = false
        return
      }
      ("regexp", "")
    }
    Some("string-2") if token != "}" || self.parser.tokenize is Quasi =>
      ("quasi", if token.has_suffix("${") { "${" } else { "`" })
    Some("number" | "number property") => ("number", "")
    Some("atom") => ("atom", "")
    Some("keyword") => {
      let word = token.to_owned()
      let ty = match word {
        "async" => "async"
        "await" | "yield" if self.parser.context is None => "variable"
        _ => keywords.get(word).map(p => p.0).unwrap_or("variable")
      }
      (ty, word)
    }
    Some("property" | "variable" | "variable-2" | "def") =>
      match token {
        "async" => ("variable", "async")
        "get" => ("variable", "get")
        "set" => ("variable", "set")
        _ => ("variable", "")
      }
    _ if token.length() <= 3 => {
      let word = token.to_owned()
      if word == "?." {
        (".", ".")
      } else if word == "=>" {
        ("=>", "=>")
      } else if word == "..." {
        ("spread", "...")
      } else if style == Some("operator") {
        ("operator", word)
      } else {
        (word, word)
      }
    }
    _ => {
      self.phase = Invalid
      self.complete = false
      return
    }
  }
  let st = self.parser
  let closed_template = ty == "quasi" &&
    closes_quote(token, '`', !(st.tokenize is Quasi) && c == '`')
  if ty == "quasi" {
    st.tokenize = if closed_template || content == "${" { Base } else { Quasi }
  }
  let cc = st.cc
  // In an object, async/get/set can name the property themselves. A following
  // name, literal or computed key instead belongs to the modified method.
  if (
      (st.last_type == "async" && cc.last() is Some(AfterProp)) ||
      cc.last() is Some(GetterSetter)
    ) &&
    !(ty is (":" | "(" | "," | "}")) {
    cc[cc.length() - 1] = ObjProp
  }
  // A class static initializer contains ordinary statements. The editor
  // grammar otherwise recovers here as if "static" were a field name.
  if ty == "{" && st.last_type == "static" && cc.last() is Some(ClassField) {
    cc[cc.length() - 1] = Statement
  }
  st.last_type = if token == "static" && cc.last() is Some(ClassBody) {
    "static"
  } else if content == "async" {
    "async"
  } else {
    ty
  }
  let empty_group = ty == ")" && cc.last() is Some(MaybeExpression)
  let closing_body = ty == "}" && st.lexical.prev is Some(_)
  // An editor may recover from a closing delimiter after a missing operand.
  // Its prefix still needs an operand to form an attribute value.
  if ty is (")" | "}" | "]") &&
    cc.last() is Some(Expression | ExpressionNoComma | Property | Expect(":")) {
    self.phase = Invalid
    self.complete = false
    return
  }
  // The boundary has no visual layout. Leave each active context unaligned
  // so pushing a grammar frame never walks its parents to inherit indentation.
  st.lexical.align = Some(false)
  // The JS parser can rewind an apparent regexp to reinterpret its opening
  // slash as division. Every accepted token starts with a fresh local cursor.
  self.cursor.pos = 0
  ignore(parse_js(st, style, ty, content, self.cursor))
  if closing_body && cc.length() == 1 && cc[0] is Expect("") {
    // Function/class expressions and arrows with a statement body can finish
    // directly at the brace. Subsequent member access or calls still apply.
    cc.push(MaybeOperatorNoComma)
  }
  let mut top = cc.length() - 1
  if top > 0 && cc[top] is Quasi {
    if !closed_template {
      self.complete = false
      return
    }
    top -= 1
  }
  self.complete = top > 0 &&
    st.lexical.prev is None &&
    cc[top] is (MaybeOperatorNoComma | MaybeOperatorComma) &&
    cc[top - 1] is (Expect("") | PopContext) &&
    ty != "import" &&
    !empty_group
}
