///|
/// Emit the name ending at `end`.
fn Lexer::word(self : Lexer, end : Int32) -> Unit {
  let line = self.line
  let word = line[self.pos:end]
  let after = next_char(line, end)
  let call = after == Some('(') ||
    (
      self.typescript() &&
      line.get(end) == Some('<') &&
      type_arguments_follow(line, end)
    )
  if self.json() {
    self.emit(
      end,
      if word is ("true" | "false" | "null") {
        atom
      } else {
        variable
      },
    )
    self.prev = Operand
    return
  }
  if self.prev is Dot {
    let tag = if self.typing {
      type_
    } else if call {
      function
    } else {
      property
    }
    self.emit(end, tag)
    self.prev = Operand
    return
  }
  if self.typing {
    self.type_word(word, end)
    return
  }
  let key = match self.top() {
    Some(Object | TypeLit(_) | EnumBody) => self.prev is Key
    Some(ClassBody) => self.prev is Start
    _ => false
  }
  if key {
    self.key_word(word, end, call)
    return
  }
  match self.decl {
    FunctionName => {
      self.emit(end, function.add(Declaration))
      self.decl = NoDecl
      self.prev = Signature
      return
    }
    ClassName if !(word is ("extends" | "implements")) => {
      self.emit(end, type_.add(Declaration))
      self.decl = ClassHead
      self.prev = Operand
      return
    }
    InterfaceName => {
      self.emit(end, type_.add(Declaration))
      self.decl = InterfaceHead
      self.prev = Operand
      return
    }
    TypeName => {
      self.emit(end, type_.add(Declaration))
      self.decl = TypeAlias
      self.prev = Operand
      return
    }
    EnumName => {
      self.emit(end, type_.add(Declaration))
      self.decl = EnumHead
      self.prev = Operand
      return
    }
    _ => ()
  }
  if self.keyword(word, end) {
    return
  }
  if self.binding() {
    let tag = if self.top() is Some(Pattern(_)) && after == Some(':') {
      property
    } else {
      declaration
    }
    self.emit(end, tag)
    if self.decl is Binding(d) && d == self.depth() {
      self.decl = Bound(d)
    }
    self.prev = Operand
    return
  }
  let arrow = line[skip_spaces(line, end):] is ['=', '>', ..]
  let tag = if arrow { declaration } else if call { function } else { variable }
  self.emit(end, tag)
  self.prev = Operand
}

///|
/// Whether a name, `[`, `#`, `*` or a string follows `end`: the word
/// before it is a modifier.
fn modifies(line : StringView, end : Int32) -> Bool {
  match next_char(line, end) {
    Some(c) => is_ident_start(c) || c is ('[' | '#' | '*' | '"' | '\'')
    None => false
  }
}

///|
/// A key of an object literal, class body, object type or enum.
fn Lexer::key_word(
  self : Lexer,
  word : StringView,
  end : Int32,
  call : Bool,
) -> Unit {
  let line = self.line
  let top = self.top()
  let modifier = match word {
    "get" | "set" | "async" => true
    "static"
    | "public"
    | "private"
    | "protected"
    | "abstract"
    | "override"
    | "declare"
    | "accessor" => top is Some(ClassBody)
    "readonly" => top is Some(ClassBody | TypeLit(_))
    _ => false
  }
  if modifier && modifies(line, end) {
    self.emit(end, keyword)
    return
  }
  if top is Some(EnumBody) {
    self.emit(end, declaration.add(Readonly))
    self.prev = Operand
    return
  }
  let optional_call = line[skip_spaces(line, end):] is ['?', '(', ..]
  if call || optional_call {
    self.emit(end, function.add(Declaration))
    self.prev = Signature
    return
  }
  let after = next_char(line, end)
  if top is Some(Object) && after != Some(':') {
    // A shorthand property is a reference to a variable.
    self.emit(end, variable)
  } else {
    self.emit(end, property)
  }
  self.prev = Operand
}

///|
/// A name in a type.
fn Lexer::type_word(self : Lexer, word : StringView, end : Int32) -> Unit {
  match word {
    "keyof"
    | "typeof"
    | "infer"
    | "extends"
    | "implements"
    | "is"
    | "asserts"
    | "readonly"
    | "unique"
    | "new"
    | "in"
    | "as" => {
      self.emit(end, keyword)
      self.prev = Expr
    }
    "const" | "this" => {
      self.emit(end, keyword)
      self.prev = Operand
    }
    "null" | "undefined" | "true" | "false" => {
      self.emit(end, atom)
      self.prev = Operand
    }
    "number"
    | "string"
    | "boolean"
    | "any"
    | "unknown"
    | "never"
    | "void"
    | "object"
    | "symbol"
    | "bigint" => {
      self.emit(end, type_.add(Builtin))
      self.prev = Operand
    }
    _ => {
      // The parameter of a type predicate: `x is T`.
      let predicate = self.line[skip_spaces(self.line, end):]
        is ['i', 's', ' ' | '\t', ..]
      self.emit(end, if predicate { variable } else { type_ })
      self.prev = Operand
    }
  }
}

///|
/// A keyword or atom, in its context. Returns false for an ordinary name.
fn Lexer::keyword(self : Lexer, word : StringView, end : Int32) -> Bool {
  let line = self.line
  let ts = self.typescript()
  let after = next_char(line, end)
  let name_follows = after is Some(c) && is_ident_start(c)
  let prev = self.prev
  match word {
    "function" => {
      self.decl = FunctionName
      self.prev = Signature
    }
    "class" => self.decl = ClassName
    "let" | "const" | "var" => {
      self.decl = Binding(self.depth())
      self.prev = Expr
    }
    "interface" if ts && name_follows => self.decl = InterfaceName
    "type" if ts &&
      (name_follows || after == Some('{')) &&
      (prev is Start || self.decl is Import) =>
      if !(self.decl is Import) {
        self.decl = TypeName
      }
    "enum" if ts && name_follows => self.decl = EnumName
    "import" =>
      if after is Some('(' | '.') {
        self.prev = Expr
      } else {
        self.decl = Import
        self.prev = Expr
      }
    "from" if self.decl is (Import | Export) => {
      self.decl = NoDecl
      self.prev = Expr
    }
    "as" if self.decl is (Import | Export) => ()
    "as" | "satisfies" if ts && prev is (Operand | Close) => {
      self.typing = true
      self.prev = Expr
    }
    "export" => {
      if after is Some('{' | '*') {
        self.decl = Export
      }
      self.prev = Start
    }
    "default" => self.prev = Start
    "extends" => {
      if ts &&
        (
          self.decl is (ClassHead | InterfaceHead) ||
          self.top() is Some(Angle(_))
        ) {
        self.typing = true
      }
      self.prev = Expr
    }
    "implements" if ts => {
      self.typing = true
      self.prev = Expr
    }
    "of" if prev is Operand => {
      self.decl = NoDecl
      self.prev = Expr
    }
    "in" => {
      self.decl = NoDecl
      self.prev = Expr
    }
    "return"
    | "typeof"
    | "instanceof"
    | "new"
    | "delete"
    | "void"
    | "throw"
    | "case"
    | "yield"
    | "await" => self.prev = Expr
    "if" | "for" | "while" | "switch" | "with" => self.prev = Start
    "catch" => self.prev = Signature
    "else" | "do" | "try" | "finally" | "break" | "continue" | "debugger" =>
      self.prev = Start
    "this" | "super" => self.prev = Operand
    "true" | "false" | "null" | "undefined" | "NaN" | "Infinity" => {
      self.emit(end, atom)
      self.prev = Operand
      return true
    }
    "async" if name_follows || after is Some('(' | '<') => ()
    "declare" | "abstract" | "namespace" | "module" if ts &&
      prev is Start &&
      (name_follows || after is Some('"' | '\'')) => ()
    "public" | "private" | "protected" | "readonly" | "override" if ts &&
      self.top() is Some(Params(init=false, ..)) &&
      name_follows => ()
    _ => return false
  }
  self.emit(end, keyword)
  true
}
