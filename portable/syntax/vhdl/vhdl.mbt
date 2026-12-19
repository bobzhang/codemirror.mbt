///|
/// VHDL (IEEE 1076-2008) as a `Mode[State]`.
///
/// The state between lines is a `/* */` comment left open, and how deep the
/// line starts inside an interface list: the parentheses of a `port`,
/// `generic` or subprogram parameter list, which often spans many lines.
///
/// Within a line, keywords and names are case-insensitive. The name after
/// `entity`, `architecture`, `component`, `package`, `configuration`, `type`
/// and `subtype` is a type declaration; the name after `function` and
/// `procedure` is a function declaration; the names after `signal`,
/// `variable`, `constant` (read-only), `file`, `alias` and `attribute`, the
/// loop variable after `for`, and the names before `:` in an interface list
/// are variable declarations. The name after `:`, `of`, `is` (in a type
/// declaration) and `return` (in a subprogram heading) is a type. `'1'` is a
/// character literal but `sig'event` is an attribute, `X"FF"` is a bit
/// string, `16#FF#` a based number, and a time unit after a number is part
/// of it. `--!` comments are doc comments.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("vhdl", initial=Code(list=0), tokenize_line~)
}

///|
/// The VHDL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line. `list` is how many parentheses deep
/// the line ends inside an interface list, or 0.
#derive(Eq, Hash, Debug)
enum State {
  Code(list~ : Int32)
  /// Inside a VHDL-2008 `/* */` comment.
  Block(list~ : Int32)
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
/// What a reserved word is.
priv enum Word {
  Plain
  /// A keyword; the `Expect` is what the next name means.
  Key(Expect)
  /// A keyword that leaves the current expectation alone (`in`, `out`,
  /// `pure`, `shared`).
  Keep
  /// A logical, shift or arithmetic operator spelled as a word.
  Op
}

///|
/// What the next name means, from the tokens before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `entity`, `type` and the like.
  TypeName
  /// After `function` and `procedure`.
  FunctionName
  /// After `signal`, `variable` and the like: each name before `:`.
  Declaration(fixed~ : Bool)
  /// After `for`: the name before `in`.
  LoopVar
  /// After `:`, `of`, `return`: a type.
  TypeRef
}

///|
/// `w` is lowercase.
fn word(w : StringView) -> Word {
  match w {
    "entity"
    | "architecture"
    | "component"
    | "package"
    | "configuration"
    | "type"
    | "subtype" => Key(TypeName)
    "function" | "procedure" => Key(FunctionName)
    "signal" | "variable" | "file" | "alias" | "attribute" =>
      Key(Declaration(fixed=false))
    "constant" => Key(Declaration(fixed=true))
    "for" => Key(LoopVar)
    "of" | "return" | "is" | "body" => Key(TypeRef)
    "in"
    | "out"
    | "inout"
    | "buffer"
    | "linkage"
    | "shared"
    | "pure"
    | "impure" => Keep
    "abs"
    | "and"
    | "mod"
    | "nand"
    | "nor"
    | "not"
    | "or"
    | "rem"
    | "rol"
    | "ror"
    | "sla"
    | "sll"
    | "sra"
    | "srl"
    | "xnor"
    | "xor" => Op
    "access"
    | "after"
    | "all"
    | "array"
    | "assert"
    | "assume"
    | "assume_guarantee"
    | "begin"
    | "block"
    | "bus"
    | "case"
    | "context"
    | "cover"
    | "default"
    | "disconnect"
    | "downto"
    | "else"
    | "elsif"
    | "end"
    | "exit"
    | "fairness"
    | "force"
    | "generate"
    | "generic"
    | "group"
    | "guarded"
    | "if"
    | "inertial"
    | "label"
    | "library"
    | "literal"
    | "loop"
    | "map"
    | "new"
    | "next"
    | "null"
    | "on"
    | "open"
    | "others"
    | "parameter"
    | "port"
    | "postponed"
    | "process"
    | "property"
    | "protected"
    | "range"
    | "record"
    | "register"
    | "reject"
    | "release"
    | "report"
    | "restrict"
    | "restrict_guarantee"
    | "select"
    | "sequence"
    | "severity"
    | "strong"
    | "then"
    | "to"
    | "transport"
    | "unaffected"
    | "units"
    | "until"
    | "use"
    | "vmode"
    | "vprop"
    | "vunit"
    | "wait"
    | "when"
    | "while"
    | "with" => Key(Nothing)
    _ => Plain
  }
}

///|
/// Types of the `std` and `ieee` libraries. `w` is lowercase.
fn is_builtin_type(w : StringView) -> Bool {
  w
  is ("bit"
  | "bit_vector"
  | "boolean"
  | "boolean_vector"
  | "character"
  | "integer"
  | "integer_vector"
  | "natural"
  | "positive"
  | "real"
  | "real_vector"
  | "string"
  | "time"
  | "time_vector"
  | "delay_length"
  | "severity_level"
  | "file_open_kind"
  | "file_open_status"
  | "std_logic"
  | "std_logic_vector"
  | "std_ulogic"
  | "std_ulogic_vector"
  | "signed"
  | "unsigned"
  | "sfixed"
  | "ufixed"
  | "float"
  | "line"
  | "text")
}

///|
/// Functions of the `std` and `ieee` libraries. `w` is lowercase.
fn is_builtin_function(w : StringView) -> Bool {
  w
  is ("rising_edge"
  | "falling_edge"
  | "to_integer"
  | "to_unsigned"
  | "to_signed"
  | "to_stdlogicvector"
  | "to_stdulogicvector"
  | "to_bitvector"
  | "to_bit"
  | "to_x01"
  | "to_01"
  | "is_x"
  | "resize"
  | "shift_left"
  | "shift_right"
  | "rotate_left"
  | "rotate_right"
  | "std_match"
  | "to_string"
  | "to_hstring"
  | "to_ostring"
  | "to_real"
  | "minimum"
  | "maximum"
  | "readline"
  | "writeline"
  | "read"
  | "write"
  | "endfile"
  | "file_open"
  | "file_close"
  | "deallocate"
  | "conv_integer"
  | "conv_std_logic_vector"
  | "conv_unsigned"
  | "conv_signed")
}

///|
/// Constants of the `std` library. `w` is lowercase.
fn is_builtin_constant(w : StringView) -> Bool {
  w is ("true" | "false" | "note" | "warning" | "error" | "failure")
}

///|
/// Units of `time`. `w` is lowercase.
fn is_time_unit(w : StringView) -> Bool {
  w is ("fs" | "ps" | "ns" | "us" | "ms" | "sec" | "min" | "hr")
}

///|
/// `w` in ASCII lowercase.
fn lower(w : StringView) -> StringView {
  for c in w {
    if c is ('A'..<='Z') {
      return w.to_lower()
    }
  }
  w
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
/// The code unit at `i`, or 0 past the end.
fn at(line : StringView, i : Int32) -> UInt16 {
  if i >= 0 && i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
/// The lowercase word starting at the first non-blank unit after `end`, or
/// an empty view.
fn next_word(line : StringView, end : Int32) -> StringView {
  let i = skip_spaces(line, end)
  let mut j = i
  while j < line.length() &&
        line[j] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
    j += 1
  }
  lower(line[i:j])
}

///|
/// The line-local context of a line being tokenized.
priv struct Context {
  mut expect : Expect
  /// Parentheses open inside an interface list, or 0 outside one.
  mut list : Int32
  /// In an interface list, before the `:` of the current item.
  mut names : Bool
  /// After `port`, `generic` or a subprogram name: the next `(` opens an
  /// interface list.
  mut opens_list : Bool
  /// In a subprogram heading, where `return` names a type.
  mut heading : Bool
  /// In a `type` or `subtype` declaration, where `is` names a type.
  mut type_decl : Bool
  /// In an attribute specification, `attribute a of x : signal is v`.
  mut attribute_spec : Bool
  /// The token before is `end`, so a following `entity` or `function`
  /// declares nothing.
  mut after_end : Bool
  /// The token before is `:`.
  mut after_colon : Bool
  /// The token before is a name or a closing bracket, so `'` is an
  /// attribute tick, not a character literal.
  mut after_value : Bool
  /// The token before is `'` as an attribute tick.
  mut after_tick : Bool
  /// The token before is a number, so a time unit belongs to it.
  mut after_number : Bool
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let (start, state) = reopen(line, state, sink)
  guard state is Code(list~) else { return state }
  let cx : Context = {
    expect: Nothing,
    list,
    names: true,
    opens_list: false,
    heading: false,
    type_decl: false,
    attribute_spec: false,
    after_end: false,
    after_colon: false,
    after_value: false,
    after_tick: false,
    after_number: false,
  }
  let mut pos = start
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let after_end = cx.after_end
    let after_colon = cx.after_colon
    let after_value = cx.after_value
    let after_tick = cx.after_tick
    let after_number = cx.after_number
    cx.after_end = false
    cx.after_colon = false
    cx.after_value = false
    cx.after_tick = false
    cx.after_number = false
    lexmatch rest {
      (re"^--.*" as s, after=_) => {
        let tag = if s.has_prefix("--!") { comment.add(Doc) } else { comment }
        sink.push(pos, n, tag)
        return Code(list=cx.list)
      }
      (re"^/\*", after=_) => {
        let (end, closed) = block_body(line, pos, pos + 2, sink)
        guard closed else { return Block(list=cx.list) }
        pos = end
      }
      (re"^`.*", after=_) => {
        // A VHDL-2019 tool directive: `` `if ``, `` `warning ``.
        sink.push(pos, n, meta)
        return Code(list=cx.list)
      }
      (re"^[0-9]*[uUsS]?[bBoOxXdD]\"[^\"]*\"?" as s, after=_) => {
        // A bit string: `X"FF"`, `8UB"1010"`.
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
      }
      (
        re"^[0-9][0-9_]*#[0-9a-fA-F_]+(?:\.[0-9a-fA-F_]*)?#(?:[eE][+\-]?[0-9_]+)?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        cx.after_number = true
      }
      (
        re"^[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9][0-9_]*)?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        cx.after_number = true
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
        let end = pos + s.length()
        let tag = name(
          line, pos, end, cx, after_end, after_colon, after_tick, after_number,
        )
        sink.push(pos, end, tag)
        pos = end
      }
      (re"^\\(?:[^\\]|\\\\)*\\" as s, after=_) => {
        // An extended identifier, `\a name\`, is never a keyword.
        let end = pos + s.length()
        let tag = if after_tick {
          property
        } else {
          plain_name(line, end, cx, line[pos:end], false)
        }
        sink.push(pos, end, tag)
        cx.after_value = true
        pos = end
      }
      (re"^'", after=_) =>
        if !after_value && at(line, pos + 2) == '\'' {
          sink.push(pos, pos + 3, string)
          pos += 3
        } else {
          sink.push(pos, pos + 1, operator)
          pos += 1
          cx.after_tick = after_value
          if !after_value {
            cx.expect = Nothing
          }
        }
      (re"^\"", after=_) => pos = string_body(line, pos, sink)
      (
        re"^(?:\?\?|\?/=|\?<=|\?>=|\?=|\?<|\?>|:=|<=|=>|>=|/=|\*\*|<<|>>|<>|[&*+\-/<>=|?@\^])" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        cx.expect = Nothing
      }
      (re"^[(\[]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if cx.list > 0 {
          cx.list += 1
        } else if cx.opens_list && c == '(' {
          cx.list = 1
          cx.names = true
        }
        cx.opens_list = false
        cx.expect = Nothing
      }
      (re"^[)\]]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if cx.list > 0 {
          cx.list -= 1
        }
        cx.expect = Nothing
        cx.after_value = true
      }
      (re"^;", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        cx.expect = Nothing
        cx.type_decl = false
        cx.attribute_spec = false
        if cx.list == 1 {
          cx.names = true
        } else if cx.list == 0 {
          cx.heading = false
          cx.opens_list = false
        }
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if !(cx.expect is Declaration(..)) {
          cx.expect = Nothing
        }
      }
      (re"^:", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        cx.expect = if cx.expect is Declaration(..) ||
          (cx.list == 1 && cx.names) {
          TypeRef
        } else {
          Nothing
        }
        cx.names = false
        cx.after_colon = true
      }
      (re"^\.", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
      }
      _ => pos += 1
    }
  }
  Code(list=cx.list)
}

///|
/// The tag of the word at `pos..end`, updating the context.
fn name(
  line : StringView,
  pos : Int32,
  end : Int32,
  cx : Context,
  after_end : Bool,
  after_colon : Bool,
  after_tick : Bool,
  after_number : Bool,
) -> @syntax.Tag {
  let w = lower(line[pos:end])
  if after_tick {
    // An attribute name: `clk'event`, `v'range`.
    cx.after_value = true
    return property
  }
  match word(w) {
    Op => {
      cx.expect = Nothing
      return operator
    }
    Keep => return keyword
    Key(then) => {
      let then = if after_end {
        Nothing
      } else {
        match w {
          "entity" | "configuration" if after_colon => Nothing
          "component" if after_colon => TypeRef
          "type" | "subtype" => {
            cx.type_decl = true
            then
          }
          "function" | "procedure" => {
            cx.heading = true
            then
          }
          "attribute" => {
            cx.attribute_spec = true
            then
          }
          "of" if cx.attribute_spec => Nothing
          "is" if !cx.type_decl => Nothing
          "return" if !cx.heading => Nothing
          "body" if cx.expect != TypeName => Nothing
          _ => then
        }
      }
      match w {
        "port" | "generic" => cx.opens_list = true
        "map" => cx.opens_list = false
        "end" => {
          cx.after_end = true
          cx.list = 0
        }
        "begin" | "process" => cx.list = 0
        "is" => cx.heading = false
        _ => ()
      }
      cx.expect = then
      return keyword
    }
    Plain => ()
  }
  cx.after_value = true
  if pos > 0 && line[pos - 1] == '.' {
    cx.expect = Nothing
    return property
  }
  if after_number && is_time_unit(w) {
    cx.after_value = false
    return number
  }
  match cx.expect {
    TypeName => {
      cx.expect = Nothing
      type_.add(Declaration)
    }
    FunctionName => {
      cx.expect = Nothing
      cx.opens_list = true
      function.add(Declaration)
    }
    Declaration(fixed~) => {
      let next = skip_spaces(line, end)
      if at(line, next) == ',' ||
        (at(line, next) == ':' && at(line, next + 1) != '=') {
        let tag = variable.add(Declaration)
        if fixed {
          tag.add(Readonly)
        } else {
          tag
        }
      } else {
        cx.expect = Nothing
        variable
      }
    }
    LoopVar => {
      cx.expect = Nothing
      if next_word(line, end) == "in" {
        variable.add(Declaration)
      } else {
        variable
      }
    }
    TypeRef => {
      cx.expect = Nothing
      if is_builtin_type(w) {
        type_.add(Builtin)
      } else {
        type_
      }
    }
    Nothing => plain_name(line, end, cx, w, true)
  }
}

///|
/// The tag of a name no keyword before it explains. `w` is lowercase.
fn plain_name(
  line : StringView,
  end : Int32,
  cx : Context,
  w : StringView,
  builtin : Bool,
) -> @syntax.Tag {
  let next = skip_spaces(line, end)
  let c = at(line, next)
  if cx.list == 1 &&
    cx.names &&
    (c == ',' || (c == ':' && at(line, next + 1) != '=')) {
    // A name in an interface list: `clk, rst : in std_logic`.
    return variable.add(Declaration)
  }
  if builtin && is_builtin_type(w) {
    type_.add(Builtin)
  } else if builtin && (w == "now" || (c == '(' && is_builtin_function(w))) {
    function.add(Builtin)
  } else if builtin && is_builtin_constant(w) {
    variable.add(Builtin).add(Readonly)
  } else if next_word(line, end) is ("port" | "generic") {
    // A component instance: `u1 : counter port map (...)`.
    type_
  } else {
    variable
  }
}

///|
/// Continue the construct open at the start of a line. Returns where code
/// resumes and the state.
fn reopen(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  match state {
    Code(..) => (0, state)
    Block(list~) => {
      let (end, closed) = block_body(line, 0, 0, sink)
      (end, if closed { Code(list~) } else { state })
    }
  }
}

///|
/// Scan a `/* */` comment from `from`, styling it from `start`. Returns
/// where it ends and whether it closed on this line.
fn block_body(
  line : StringView,
  start : Int32,
  from : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  for i = from; i + 1 < n; i = i + 1 {
    if line[i] == '*' && line[i + 1] == '/' {
      sink.push(start, i + 2, comment)
      return (i + 2, true)
    }
  }
  sink.push(start, n, comment)
  (n, false)
}

///|
/// Scan a string from its opening quote at `pos`; `""` is an escaped
/// quote. A string ends at the end of its line. Returns where it ends.
fn string_body(
  line : StringView,
  pos : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let mut run = pos
  let mut i = pos + 1
  while i < n {
    if line[i] == '"' {
      if at(line, i + 1) == '"' {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      sink.push(run, i + 1, string)
      return i + 1
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}
