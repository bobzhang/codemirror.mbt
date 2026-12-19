///|
/// Haxe as a `Mode[State]`.
///
/// The state between lines is the construct left open at the end of a
/// line: a `/* */` comment, a string (Haxe strings may span lines), or the
/// code inside a single-quoted string's `${ }`, with how many braces are
/// open inside it and what is open within it in turn.
///
/// Within a line, a name after `.` is a property, a name before `(` is a
/// call, capitalized names are types, and the name after `var`, `final`,
/// `function`, `class`, `typedef` and the like is a declaration, as are
/// function, `catch` and `for` parameters. `name:` after `{` or `,` inside
/// braces is a field of an object literal or structure type. `#if` and its
/// condition, `#end` and `@:meta` are meta; `~/re/g` is a regexp.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("haxe", initial=Code, tokenize_line~)
}

///|
/// The Haxe mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `/* */`; `/** */` is a doc comment.
  Block(doc~ : Bool)
  /// Inside a string quoted with `quote`.
  Str(quote~ : UInt16)
  /// Inside the `${ }` of a single-quoted string, with `braces` more braces
  /// open, and `inner` open within that code.
  Interp(braces~ : Int32, inner~ : State)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
/// What a word is when no context overrides it.
priv enum Word {
  Plain
  /// A keyword; `then` is what follows it.
  Key(Expect)
  /// A type from the standard library's top level.
  BuiltinType
  /// `this` and `super`.
  BuiltinName
  /// `trace`.
  BuiltinFunction
}

///|
/// What the next tokens mean, from the token before them.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `class`, `interface`, `enum`, `abstract` and `typedef`.
  TypeName
  /// After `var` and `final`.
  VarName
  /// After `function`.
  FunctionName
  /// After a function's name or `catch`: the next `(` opens parameters.
  Params
  /// After a variable's name: a `(` opens its accessors `(get, set)`.
  Accessors
  /// After `for`: the next `(` opens the loop head.
  ForHead
  /// After `package`, `import` and `using`, up to `;`.
  Path
}

///|
fn word(w : StringView) -> Word {
  match w {
    "class" | "interface" | "enum" | "abstract" | "typedef" => Key(TypeName)
    "var" | "final" => Key(VarName)
    "function" => Key(FunctionName)
    "catch" => Key(Params)
    "for" => Key(ForHead)
    "package" | "import" | "using" => Key(Path)
    "break"
    | "case"
    | "cast"
    | "continue"
    | "default"
    | "do"
    | "dynamic"
    | "else"
    | "extends"
    | "extern"
    | "false"
    | "if"
    | "implements"
    | "in"
    | "inline"
    | "is"
    | "macro"
    | "new"
    | "null"
    | "overload"
    | "override"
    | "private"
    | "public"
    | "return"
    | "static"
    | "switch"
    | "throw"
    | "true"
    | "try"
    | "untyped"
    | "while" => Key(Nothing)
    "Any"
    | "Array"
    | "ArrayAccess"
    | "Bool"
    | "Class"
    | "Date"
    | "Dynamic"
    | "EReg"
    | "Enum"
    | "EnumValue"
    | "Float"
    | "Int"
    | "IntIterator"
    | "Iterable"
    | "Iterator"
    | "KeyValueIterable"
    | "KeyValueIterator"
    | "Lambda"
    | "Map"
    | "Math"
    | "Null"
    | "Reflect"
    | "Std"
    | "String"
    | "StringBuf"
    | "StringTools"
    | "Sys"
    | "Type"
    | "UInt"
    | "Void"
    | "Xml" => BuiltinType
    "this" | "super" => BuiltinName
    "trace" => BuiltinFunction
    _ => Plain
  }
}

///|
/// Where the scan is within a line.
priv enum Lex {
  InCode
  InBlock(Bool)
  InStr(UInt16)
}

///|
/// What an open bracket means for the names inside it.
#derive(Eq)
priv enum Role {
  Plain
  /// A function's or `catch`'s parameter list.
  Params
  /// A variable's accessors, `(get, never)`.
  Accessors
  /// A `for (` head.
  ForHead
}

///|
/// A bracket open on this line, or a string's `${` open at its start.
priv enum Frame {
  Interp
  Paren(Role)
  Bracket
  Brace
  /// The `<` of type parameters.
  Angle
}

///|
/// The previous token, as far as object-literal keys care.
#derive(Eq)
priv enum Prev {
  /// Nothing yet on this line, `{` or `,`.
  Opener
  Other
}

///|
priv struct Ctx {
  line : StringView
  sink : @syntax.TokenSink
  frames : Array[Frame]
  mut lex : Lex
  mut expect : Expect
  mut prev : Prev
  /// The next name in a parameter list is a parameter.
  mut param_start : Bool
  /// The bracket depth of a `var a, b` list, or -1.
  mut var_list : Int32
  /// Between `case` and its `:`.
  mut in_case : Bool
  /// The previous token was a type or a declared name, so `<` opens
  /// type parameters.
  mut typeish : Bool
}

///|
fn skip_spaces(line : StringView, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The first non-blank code unit at or after `pos`, or 0 at the end.
fn next_char(line : StringView, pos : Int32) -> UInt16 {
  let i = skip_spaces(line, pos)
  if i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let frames = []
  let lex = rebuild(state, frames)
  let ctx : Ctx = {
    line,
    sink,
    frames,
    lex,
    expect: Nothing,
    prev: Opener,
    param_start: false,
    var_list: -1,
    in_case: false,
    typeish: false,
  }
  let n = line.length()
  let mut pos = 0
  while pos < n {
    pos = match ctx.lex {
      InBlock(doc) => block_body(ctx, pos, pos, doc)
      InStr(quote) => string_body(ctx, pos, quote)
      InCode => code_token(ctx, pos)
    }
  }
  finish(ctx.frames, ctx.lex)
}

///|
/// Push the frames of the `${` open at the start of a line and return
/// where the scan resumes.
fn rebuild(state : State, frames : Array[Frame]) -> Lex {
  match state {
    Code => InCode
    Block(doc~) => InBlock(doc)
    Str(quote~) => InStr(quote)
    Interp(braces~, inner~) => {
      frames.push(Interp)
      for _ in 0..<braces {
        frames.push(Brace)
      }
      rebuild(inner, frames)
    }
  }
}

///|
/// The state at the end of a line: only the `${` frames and the braces
/// inside them outlive the line.
fn finish(frames : Array[Frame], lex : Lex) -> State {
  let mut state = match lex {
    InCode => Code
    InBlock(doc) => Block(doc~)
    InStr(quote) => Str(quote~)
  }
  let mut braces = 0
  for i = frames.length() - 1; i >= 0; i = i - 1 {
    match frames[i] {
      Brace => braces += 1
      Interp => {
        state = Interp(braces~, inner=state)
        braces = 0
      }
      _ => ()
    }
  }
  state
}

///|
/// Scan a block comment from `from`, styling it from `start`.
fn block_body(ctx : Ctx, start : Int32, from : Int32, doc : Bool) -> Int32 {
  let line = ctx.line
  let n = line.length()
  let tag = if doc { doc_comment } else { comment }
  let mut i = from
  while i + 1 < n {
    if line[i] == '*' && line[i + 1] == '/' {
      ctx.sink.push(start, i + 2, tag)
      ctx.lex = InCode
      return i + 2
    }
    i += 1
  }
  ctx.sink.push(start, n, tag)
  ctx.lex = InBlock(doc)
  n
}

///|
/// Scan a string body from `from` up to its close, an interpolation, or
/// the end of the line.
fn string_body(ctx : Ctx, from : Int32, quote : UInt16) -> Int32 {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    if c == quote {
      sink.push(run, i + 1, string)
      ctx.lex = InCode
      ctx.prev = Other
      ctx.typeish = false
      return i + 1
    }
    if c == '\\' {
      let rest = line[i:]
      let size = lexmatch rest {
        (
          re"^\\(?:x[0-9a-fA-F]{2}|u[{][0-9a-fA-F]+[}]|u[0-9a-fA-F]{4}|[0-7]{1,3})" as s,
          after=_,
        ) => s.length()
        _ => if i + 1 < n { 2 } else { 1 }
      }
      sink.push(run, i, string)
      sink.push(i, i + size, escape)
      i += size
      run = i
      continue
    }
    if c == '$' && quote == '\'' && i + 1 < n {
      let rest = line[i + 1:]
      lexmatch rest {
        (re"^[$]", after=_) => {
          sink.push(run, i, string)
          sink.push(i, i + 2, escape)
          i += 2
          run = i
          continue
        }
        (re"^[{]", after=_) => {
          sink.push(run, i, string)
          sink.push(i, i + 2, escape)
          ctx.frames.push(Interp)
          ctx.lex = InCode
          ctx.expect = Nothing
          ctx.prev = Other
          ctx.typeish = false
          return i + 2
        }
        (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
          sink.push(run, i, string)
          sink.push(i, i + 1, escape)
          let end = i + 1 + s.length()
          let tag = match word(s) {
            BuiltinName => builtin_variable
            _ => variable
          }
          sink.push(i + 1, end, tag)
          i = end
          run = i
          continue
        }
        _ => ()
      }
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}

///|
/// The role of the innermost bracket open on this line, if it is a
/// parenthesis.
fn Ctx::paren_role(self : Ctx) -> Role? {
  match self.frames.last() {
    Some(Paren(role)) => Some(role)
    _ => None
  }
}

///|
/// Close the innermost bracket that `close` matches. Returns whether that
/// closed a `${`.
fn Ctx::close(self : Ctx, close : UInt16) -> Bool {
  let frames = self.frames
  while frames.last() is Some(top) {
    match (top, close) {
      (Interp, '}') => {
        ignore(frames.pop())
        return true
      }
      (Interp, _) => return false
      (Paren(_), ')') | (Bracket, ']') | (Brace, '}') => {
        ignore(frames.pop())
        return false
      }
      // Something unclosed inside: drop it, unless the closer cannot
      // belong further out.
      (Brace, _) => return false
      _ => ignore(frames.pop())
    }
  }
  false
}

///|
/// Tokenize one token of code at `pos`, or skip a space. Returns where the
/// next token starts.
fn code_token(ctx : Ctx, pos : Int32) -> Int32 {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  let c = line[pos]
  if c is (' ' | '\t') {
    return pos + 1
  }
  let rest = line[pos:]
  let prev = ctx.prev
  let typeish = ctx.typeish
  let param_start = ctx.param_start
  ctx.prev = Other
  ctx.typeish = false
  ctx.param_start = false
  if c == '<' && typeish && pos > 0 && is_name_char(line[pos - 1]) {
    sink.push(pos, pos + 1, punctuation)
    ctx.frames.push(Angle)
    return pos + 1
  }
  if c == '>' && ctx.frames.last() is Some(Angle) {
    sink.push(pos, pos + 1, punctuation)
    ignore(ctx.frames.pop())
    ctx.typeish = true
    return pos + 1
  }
  if c == '?' && param_start {
    // An optional parameter, `?name`.
    sink.push(pos, pos + 1, operator)
    ctx.param_start = true
    return pos + 1
  }
  lexmatch rest {
    (re"^//.*", after=_) => {
      sink.push(pos, n, comment)
      ctx.prev = prev
      ctx.typeish = typeish
      ctx.param_start = param_start
      n
    }
    (re"^/\*\*/", after=_) => {
      sink.push(pos, pos + 4, comment)
      ctx.prev = prev
      ctx.typeish = typeish
      ctx.param_start = param_start
      pos + 4
    }
    (re"^/\*", after=_) => {
      let doc = rest.length() > 2 && rest[2] == '*'
      ctx.prev = prev
      ctx.typeish = typeish
      ctx.param_start = param_start
      block_body(ctx, pos, pos + 2, doc)
    }
    (re"^[\"']", after=_) => {
      sink.push(pos, pos + 1, string)
      ctx.lex = InStr(c)
      ctx.expect = Nothing
      pos + 1
    }
    (re"^~/", after=_) => {
      let mut i = pos + 2
      while i < n && line[i] != '/' {
        i += if line[i] == '\\' { 2 } else { 1 }
      }
      i = if i < n { i + 1 } else { n }
      while i < n && line[i] is ('g' | 'i' | 'm' | 's' | 'u') {
        i += 1
      }
      sink.push(pos, i, regexp)
      i
    }
    (re"^#(?:if|elseif)\b" as s, after=_) => {
      let end = condition_end(line, skip_spaces(line, pos + s.length()))
      sink.push(pos, end, meta)
      ctx.prev = prev
      end
    }
    (re"^#[a-zA-Z_]+", after=_) => {
      let end = word_end(line, pos + 1)
      sink.push(pos, end, meta)
      ctx.prev = prev
      end
    }
    (re"^@:?[a-zA-Z_][a-zA-Z0-9_]*(?:\.[a-zA-Z_][a-zA-Z0-9_]*)*" as s, after=_) => {
      sink.push(pos, pos + s.length(), meta)
      ctx.prev = prev
      ctx.param_start = param_start
      pos + s.length()
    }
    (
      re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:[0-9][0-9_]*(?:\.[0-9][0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9_]+)?)(?:[iu](?:8|16|32|64)|f64)?" as s,
      after=_,
    ) => {
      sink.push(pos, pos + s.length(), number)
      ctx.expect = Nothing
      pos + s.length()
    }
    (re"^[$][a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
      sink.push(pos, pos + s.length(), variable)
      pos + s.length()
    }
    (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) =>
      name(ctx, pos, pos + s.length(), s, prev, param_start)
    (re"^\.\.\.", after=_) => {
      sink.push(pos, pos + 3, operator)
      ctx.expect = Nothing
      pos + 3
    }
    (re"^(?:=>|->)" as s, after=_) => {
      sink.push(pos, pos + 2, operator)
      // `for (key => value in map)` declares both.
      if s == "=>" && ctx.paren_role() is Some(ForHead) {
        ctx.param_start = true
      }
      if ctx.frames.last() is Some(Angle) {
        ctx.typeish = false
      } else {
        ctx.expect = Nothing
      }
      pos + 2
    }
    (re"^[+\-*/%=<>!&|\^~?]+" as s, after=_) => {
      sink.push(pos, pos + s.length(), operator)
      if ctx.frames.last() is Some(Angle) {
        ()
      } else if ctx.expect != Path {
        ctx.expect = Nothing
      }
      pos + s.length()
    }
    (re"^[(]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      let role : Role = match ctx.expect {
        Params | FunctionName => Params
        Accessors => Accessors
        ForHead => ForHead
        _ => Plain
      }
      ctx.param_start = role != Plain
      ctx.frames.push(Paren(role))
      ctx.expect = Nothing
      pos + 1
    }
    (re"^[\[]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.frames.push(Bracket)
      ctx.expect = Nothing
      pos + 1
    }
    (re"^[{]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.frames.push(Brace)
      ctx.prev = Opener
      ctx.expect = Nothing
      ctx.in_case = false
      pos + 1
    }
    (re"^[)\]}]", after=_) => {
      if ctx.close(c) {
        sink.push(pos, pos + 1, escape)
        ctx.lex = InStr('\'')
      } else {
        sink.push(pos, pos + 1, punctuation)
      }
      ctx.expect = Nothing
      pos + 1
    }
    (re"^,", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.prev = Opener
      match ctx.frames.last() {
        Some(Angle) => ()
        Some(Paren(Params | Accessors)) => ctx.param_start = true
        _ =>
          if ctx.var_list == ctx.frames.length() {
            ctx.expect = VarName
          } else if ctx.expect != Path {
            ctx.expect = Nothing
          }
      }
      pos + 1
    }
    (re"^;", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.expect = Nothing
      ctx.var_list = -1
      ctx.in_case = false
      pos + 1
    }
    (re"^:", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.expect = Nothing
      ctx.in_case = false
      pos + 1
    }
    (re"^\.", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      pos + 1
    }
    _ => {
      if c < 0x80 {
        sink.push(pos, pos + 1, punctuation)
        ctx.expect = Nothing
      }
      pos + 1
    }
  }
}

///|
/// The end of a `#if` condition starting at `pos`: `!`, then a name or a
/// parenthesized expression.
fn condition_end(line : StringView, pos : Int32) -> Int32 {
  let n = line.length()
  let mut i = pos
  while i < n && line[i] == '!' {
    i += 1
  }
  if i < n && line[i] == '(' {
    let mut depth = 0
    while i < n {
      match line[i] {
        '(' => depth += 1
        ')' => {
          depth -= 1
          if depth == 0 {
            return i + 1
          }
        }
        _ => ()
      }
      i += 1
    }
    n
  } else {
    word_end(line, i)
  }
}

///|
fn is_name_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// The end of a dotted name starting at `pos`.
fn word_end(line : StringView, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() &&
        line[i] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '.') {
    i += 1
  }
  i
}

///|
/// Tokenize the name `s` at `start..end`.
fn name(
  ctx : Ctx,
  start : Int32,
  end : Int32,
  s : StringView,
  prev : Prev,
  param_start : Bool,
) -> Int32 {
  let line = ctx.line
  let after_dot = start > 0 &&
    line[start - 1] == '.' &&
    !(start > 1 && line[start - 2] == '.')
  let next = next_char(line, end)
  let capitalized = s[0] is ('A'..<='Z')
  let expect = ctx.expect
  let push = (tag : @syntax.Tag) => ctx.sink.push(start, end, tag)
  // Keywords, and the words that act as keywords in one place.
  if !after_dot {
    match word(s) {
      Key(then) => {
        push(keyword)
        if s == "case" {
          ctx.in_case = true
        }
        match then {
          Nothing => if expect != Path { ctx.expect = Nothing }
          VarName => {
            ctx.expect = VarName
            ctx.var_list = ctx.frames.length()
          }
          _ => ctx.expect = then
        }
        return end
      }
      _ => ()
    }
    if ctx.paren_role() is Some(Accessors) &&
      s is ("get" | "set" | "never" | "null" | "default" | "dynamic") {
      push(keyword)
      return end
    }
    if s is ("from" | "to") && next is ('A'..<='Z') {
      // `abstract A(Int) from Int to Int`
      push(keyword)
      return end
    }
  }
  let builtin = word(s)
  match expect {
    Path => {
      push(
        if !capitalized {
          variable
        } else if builtin is BuiltinType {
          builtin_type
        } else {
          type_
        },
      )
      return end
    }
    TypeName => {
      push(type_.add(Declaration))
      ctx.expect = Nothing
      ctx.typeish = true
      return end
    }
    VarName => {
      push(variable.add(Declaration))
      ctx.expect = if next == '(' { Accessors } else { Nothing }
      ctx.typeish = false
      return end
    }
    FunctionName => {
      push(function.add(Declaration))
      ctx.expect = Params
      ctx.typeish = true
      return end
    }
    _ => ()
  }
  if param_start && ctx.paren_role() is Some(Params | ForHead) {
    push(variable.add(Declaration))
    return end
  }
  if !after_dot &&
    !ctx.in_case &&
    prev == Opener &&
    next == ':' &&
    ctx.frames.last() is (Some(Brace) | None) {
    push(property)
    return end
  }
  if !(ctx.frames.last() is Some(Angle)) {
    ctx.expect = Nothing
  }
  let tag = match builtin {
    BuiltinType if !after_dot => {
      ctx.typeish = true
      builtin_type
    }
    BuiltinName if !after_dot => builtin_variable
    BuiltinFunction if !after_dot => builtin_function
    _ if capitalized => {
      ctx.typeish = true
      type_
    }
    _ if next == '(' => function
    _ if after_dot => property
    _ => variable
  }
  push(tag)
  end
}
