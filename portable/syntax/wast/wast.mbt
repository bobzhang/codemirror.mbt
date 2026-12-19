///|
/// The WebAssembly text format as a `Mode[Int]`. The state is the depth of
/// open `(; ;)` block comments, which nest; 0 is code. Strings and `;;`
/// comments end with their line.
pub fn mode() -> @syntax.Mode[Int32] {
  @syntax.Mode::new("wast", initial=0, tokenize_line~)
}

///|
/// The WebAssembly text mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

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
/// What an `$identifier` names, from the keyword before it.
priv enum Names {
  Other
  /// After `func`.
  Function
  /// After `call`, `return_call` and `ref.func`: a function reference.
  FunctionRef
  /// After `type`: a definition when a `(` follows it, else a reference.
  Type
  /// After `param`, `local`, `global`, `memory`, `table` and the like, and
  /// after the labels of `block`, `loop` and `if`.
  Binding
}

///|
fn names_after(word : StringView) -> Names {
  match word {
    "func" => Function
    "call" | "return_call" | "ref.func" | "start" => FunctionRef
    "type" => Type
    "param"
    | "local"
    | "global"
    | "memory"
    | "table"
    | "elem"
    | "data"
    | "tag"
    | "block"
    | "loop"
    | "if"
    | "field" => Binding
    _ => Other
  }
}

///|
fn is_value_type(word : StringView) -> Bool {
  word
  is ("i32"
  | "i64"
  | "f32"
  | "f64"
  | "v128"
  | "i8"
  | "i16"
  | "funcref"
  | "externref"
  | "anyref"
  | "eqref"
  | "i31ref"
  | "structref"
  | "arrayref"
  | "exnref"
  | "nullref"
  | "nullfuncref"
  | "nullexternref")
}

///|
/// Tokenize a block comment from `at`, at nesting `depth`. Returns the
/// offset after it closed, or the depth still open at the line end.
fn block_comment(
  line : StringView,
  at : Int32,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> Result[Int32, Int32] {
  let mut depth = depth
  for i = at; i < line.length(); {
    if line[i] == '(' && i + 1 < line.length() && line[i + 1] == ';' {
      depth += 1
      continue i + 2
    }
    if line[i] == ';' && i + 1 < line.length() && line[i + 1] == ')' {
      depth -= 1
      if depth == 0 {
        sink.push(at, i + 2, comment)
        return Ok(i + 2)
      }
      continue i + 2
    }
    continue i + 1
  }
  sink.push(at, line.length(), comment)
  Err(depth)
}

///|
/// Tokenize a string's text after its opening quote.
fn string_body(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  for i = at; i < line.length(); {
    match line[i] {
      '"' => {
        sink.push(i, i + 1, string)
        return i + 1
      }
      '\\' => {
        let end = lexmatch line[i:] {
          (re"^\\u[{][0-9a-fA-F_]*[}]" as s, after=_) => i + s.length()
          (re"^\\[0-9a-fA-F]{2}" as s, after=_) => i + s.length()
          _ => (i + 2).min(line.length())
        }
        sink.push(i, end, escape)
        continue end
      }
      _ => {
        sink.push(i, i + 1, string)
        continue i + 1
      }
    }
  }
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let mut start = 0
  if depth > 0 {
    match block_comment(line, 0, depth, sink) {
      Ok(end) => start = end
      Err(depth) => return depth
    }
  }
  let mut names = Other
  for at = start, view = line[start:] {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^;;.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^\(;", after=_) => {
        sink.push(at, at + 2, comment)
        match block_comment(line, at + 2, 1, sink) {
          Ok(end) => continue end, line[end:]
          Err(depth) => return depth
        }
      }
      (re"^[()]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let end = string_body(line, at + 1, sink)
        names = Other
        continue end, line[end:]
      }
      (re"^\$[0-9A-Za-z!#$%&'*+\-./:<=>?@\\^_`|~]+" as s, after=rest) => {
        let end = at + s.length()
        let tag = match names {
          Function => function.add(Declaration)
          FunctionRef => function
          Type =>
            if rest.trim_start(chars=" \t") is ['(', ..] {
              type_.add(Declaration)
            } else {
              type_
            }
          Binding => variable.add(Declaration)
          Other => variable
        }
        sink.push(at, end, tag)
        names = Other
        continue end, rest
      }
      (
        re"^[+\-]?(?:nan(?::0x[0-9a-fA-F_]+)?|inf|0x[0-9a-fA-F_]+(?:\.[0-9a-fA-F_]*)?(?:[pP][+\-]?[0-9_]+)?|[0-9][0-9_]*(?:\.[0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        names = Other
        continue at + s.length(), rest
      }
      (re"^[a-z][0-9A-Za-z_.]*" as s, after=rest) => {
        let end = at + s.length()
        if is_value_type(s) {
          sink.push(at, end, type_.add(Builtin))
        } else {
          sink.push(at, end, keyword)
        }
        names = names_after(s)
        continue end, rest
      }
      (re"^=", after=rest) => {
        sink.push(at, at + 1, operator)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
  0
}
