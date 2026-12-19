///|
/// TTCN-3 (with the TITAN preprocessor's `#` lines) as a `Mode[State]`.
///
/// Block comments and strings may span lines. Reserved words are keywords;
/// the predefined conversion functions and the timer, port, component and
/// verdict operations (`t.start`, `p.send`, `setverdict`) are built-in
/// functions; verdicts, booleans, `null` and `omit` are built-in constants.
/// The name a definition introduces is a declaration: a function, test case
/// or altstep, a type after `type` and its kind, a variable, constant,
/// template or timer after its type, and a module.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("ttcn", initial=Code, tokenize_line~)
}

///|
/// The TTCN-3 mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  BlockComment
  /// Inside a string opened by this quote.
  Quoted(Char)
}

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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// What a reserved word is.
priv enum Word {
  /// `function`, `testcase`, `altstep`, `signature`: a function name follows.
  FunctionKeyword
  /// `type`: a type's kind, then its name.
  TypeKeyword
  /// `var`, `const`, `template`, `timer`, `modulepar`: a type, then a name.
  DeclarationKeyword
  /// `module`: a module name follows.
  ModuleKeyword
  Keyword
  BuiltinType
  BuiltinFunction
  Constant
}

///|
fn reserved(word : StringView) -> Word? {
  match word {
    "function" | "testcase" | "altstep" | "signature" => Some(FunctionKeyword)
    "type" => Some(TypeKeyword)
    "var" | "const" | "template" | "modulepar" => Some(DeclarationKeyword)
    "module" => Some(ModuleKeyword)
    "activate"
    | "address"
    | "alive"
    | "all"
    | "alt"
    | "and"
    | "and4b"
    | "any"
    | "break"
    | "case"
    | "complement"
    | "component"
    | "continue"
    | "control"
    | "deactivate"
    | "display"
    | "do"
    | "else"
    | "encode"
    | "enumerated"
    | "except"
    | "exception"
    | "execute"
    | "extends"
    | "extension"
    | "external"
    | "for"
    | "friend"
    | "from"
    | "goto"
    | "group"
    | "if"
    | "ifpresent"
    | "import"
    | "in"
    | "infinity"
    | "inout"
    | "interleave"
    | "label"
    | "language"
    | "length"
    | "log"
    | "match"
    | "message"
    | "mixed"
    | "mod"
    | "modifies"
    | "mtc"
    | "noblock"
    | "not"
    | "not4b"
    | "nowait"
    | "of"
    | "on"
    | "optional"
    | "or"
    | "or4b"
    | "out"
    | "override"
    | "param"
    | "pattern"
    | "permutation"
    | "port"
    | "private"
    | "procedure"
    | "public"
    | "record"
    | "recursive"
    | "rem"
    | "repeat"
    | "return"
    | "runs"
    | "select"
    | "self"
    | "sender"
    | "set"
    | "subset"
    | "superset"
    | "system"
    | "to"
    | "union"
    | "value"
    | "valueof"
    | "variant"
    | "while"
    | "with"
    | "xor"
    | "xor4b" => Some(Keyword)
    "anytype"
    | "bitstring"
    | "boolean"
    | "char"
    | "charstring"
    | "default"
    | "float"
    | "hexstring"
    | "integer"
    | "objid"
    | "octetstring"
    | "universal"
    | "verdicttype"
    | "timer" => Some(BuiltinType)
    "bit2hex"
    | "bit2int"
    | "bit2oct"
    | "bit2str"
    | "char2int"
    | "char2oct"
    | "decomp"
    | "decvalue"
    | "encvalue"
    | "enum2int"
    | "float2int"
    | "float2str"
    | "hex2bit"
    | "hex2int"
    | "hex2oct"
    | "hex2str"
    | "int2bit"
    | "int2char"
    | "int2float"
    | "int2hex"
    | "int2oct"
    | "int2str"
    | "int2unichar"
    | "isbound"
    | "ischosen"
    | "ispresent"
    | "isvalue"
    | "lengthof"
    | "log2str"
    | "oct2bit"
    | "oct2char"
    | "oct2hex"
    | "oct2int"
    | "oct2str"
    | "regexp"
    | "replace"
    | "rnd"
    | "sizeof"
    | "str2bit"
    | "str2float"
    | "str2hex"
    | "str2int"
    | "str2oct"
    | "substr"
    | "unichar2char"
    | "unichar2int"
    // Timer, port, component, verdict and other operations.
    | "read"
    | "running"
    | "start"
    | "stop"
    | "timeout"
    | "call"
    | "catch"
    | "check"
    | "clear"
    | "getcall"
    | "getreply"
    | "halt"
    | "raise"
    | "receive"
    | "reply"
    | "send"
    | "trigger"
    | "create"
    | "connect"
    | "disconnect"
    | "done"
    | "kill"
    | "killed"
    | "map"
    | "unmap"
    | "getverdict"
    | "setverdict"
    | "action"
    | "apply"
    | "derefers"
    | "refers" => Some(BuiltinFunction)
    "error"
    | "fail"
    | "inconc"
    | "none"
    | "pass"
    | "true"
    | "false"
    | "null"
    | "NULL"
    | "omit" => Some(Constant)
    _ => None
  }
}

///|
/// What the next user name declares.
priv enum Expect {
  Nothing
  FunctionName
  /// After `type` and its kind; a name followed by another name is the
  /// base type.
  TypeName
  /// After `var` and the like; `readonly` after `const`.
  Name(Bool)
  /// After `module` (a declaration) or `import from`.
  ModuleName(Bool)
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
fn word_end(line : StringView, start : Int32) -> Int32 {
  let mut i = start
  while i < line.length() && is_word(line[i]) {
    i += 1
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// Whether a user name (not a reserved word) follows `from`, so the name
/// before it is a type.
fn name_follows(line : StringView, from : Int32) -> Bool {
  let start = skip_spaces(line, from)
  guard start < line.length() && line[start] is ('a'..<='z' | 'A'..<='Z') else {
    return false
  }
  let word = line[start:word_end(line, start)]
  match reserved(word) {
    None | Some(BuiltinType) => true
    _ => false
  }
}

///|
/// The rest of a string from `start`, after its opening quote. A
/// bitstring, hexstring or octetstring takes its `B`, `H` or `O` suffix.
fn quoted(
  line : StringView,
  start : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> Int32? {
  let n = line.length()
  let q = quote.to_int().to_uint16()
  let mut i = start
  let mut run = start
  while i < n {
    let c = line[i]
    if c == '\\' && i + 1 < n {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
    } else if c == q && quote == '"' && i + 1 < n && line[i + 1] == q {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
    } else if c == q {
      let end = if i + 1 < n &&
        line[i + 1] is ('B' | 'H' | 'O' | 'b' | 'h' | 'o') {
        i + 2
      } else {
        i + 1
      }
      sink.push(run, end, string)
      return Some(end)
    } else {
      i += 1
    }
  }
  sink.push(run, n, string)
  None
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = 0
  match state {
    Code => ()
    BlockComment =>
      match line.find("*/") {
        Some(end) => {
          sink.push(0, end + 2, comment)
          i = end + 2
        }
        None => {
          sink.push(0, n, comment)
          return state
        }
      }
    Quoted(q) =>
      match quoted(line, 0, q, sink) {
        Some(end) => i = end
        None => return state
      }
  }
  let mut expect = Nothing
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match line[i + 2:].find("*/") {
          Some(end) => {
            sink.push(i, i + end + 4, comment)
            i += end + 4
          }
          None => {
            sink.push(i, n, comment)
            return BlockComment
          }
        }
      '#' if skip_spaces(line, 0) == i => {
        // A preprocessor line.
        sink.push(i, n, meta)
        break
      }
      '"' | '\'' => {
        let q = c.to_int().unsafe_to_char()
        sink.push(i, i + 1, string)
        match quoted(line, i + 1, q, sink) {
          Some(end) => i = end
          None => return Quoted(q)
        }
      }
      '0'..<='9' => {
        let end = lexmatch line[i:] {
          (re"^[0-9]+(\.[0-9]+)?([eE][+\-]?[0-9]+)?" as s, after=_) =>
            s.length()
          _ => 1
        }
        sink.push(i, i + end, number)
        i += end
      }
      '%' if i + 1 < n && line[i + 1] is ('a'..<='z' | 'A'..<='Z') => {
        // A predefined macro: `%definitionId`.
        let end = word_end(line, i + 1)
        sink.push(i, end, constant)
        i = end
      }
      '@' if i + 1 < n && line[i + 1] is ('a'..<='z') => {
        // A modifier: `@try`, `@catch`, `@lazy`, `@deterministic`.
        let end = word_end(line, i + 1)
        sink.push(i, end, keyword)
        i = end
      }
      'a'..<='z' | 'A'..<='Z' => {
        let end = word_end(line, i)
        let word = line[i:end]
        let after = skip_spaces(line, end)
        let tag = match reserved(word) {
          Some(FunctionKeyword) => {
            expect = FunctionName
            keyword
          }
          Some(TypeKeyword) => {
            expect = TypeName
            keyword
          }
          Some(DeclarationKeyword) => {
            expect = Name(word == "const")
            keyword
          }
          Some(ModuleKeyword) => {
            expect = ModuleName(true)
            keyword
          }
          Some(Keyword) => {
            if word == "from" && expect is Nothing {
              expect = ModuleName(false)
            }
            keyword
          }
          Some(BuiltinType) => {
            if word == "timer" && expect is Nothing {
              expect = Name(false)
            }
            builtin_type
          }
          Some(BuiltinFunction) => builtin_function
          Some(Constant) => constant
          None =>
            match expect {
              FunctionName => {
                expect = Nothing
                function.add(Declaration)
              }
              ModuleName(declaration) => {
                expect = Nothing
                if declaration {
                  meta.add(Declaration)
                } else {
                  meta
                }
              }
              TypeName | Name(_) if name_follows(line, end) => type_
              TypeName => {
                expect = Nothing
                type_.add(Declaration)
              }
              Name(is_const) => {
                expect = Nothing
                let tag = variable.add(Declaration)
                if is_const {
                  tag.add(Readonly)
                } else {
                  tag
                }
              }
              Nothing =>
                if after < n && line[after] == '(' {
                  function
                } else if i > 0 && line[i - 1] == '.' {
                  property
                } else {
                  variable
                }
            }
        }
        sink.push(i, end, tag)
        i = end
      }
      ':' if i + 1 < n && line[i + 1] == '=' => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '-' if i + 1 < n && line[i + 1] == '>' => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '.' if i + 1 < n && line[i + 1] == '.' => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '+' | '-' | '*' | '&' | '@' | '=' | '<' | '>' | '!' | '/' => {
        let mut j = i + 1
        while j < n && line[j] is ('=' | '<' | '>' | '@') {
          j += 1
        }
        sink.push(i, j, operator)
        i = j
      }
      '[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | '\\' | ':' | '?' | '.' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
  Code
}
