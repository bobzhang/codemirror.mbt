///|
/// Verilog (IEEE 1364-2005), or SystemVerilog (IEEE 1800-2017) when
/// `systemverilog` is set, as a `Mode[State]`.
///
/// The state between lines is the construct left open at the end of a
/// line: a `/* */` comment, a `(* *)` attribute, a string continued with a
/// trailing backslash, or a SystemVerilog `"""` string.
///
/// Within a line, `` `directives`` and `` `macros`` are meta, as are
/// `$system` tasks and attributes. The name after `module`, `interface`,
/// `class` and the like is a type declaration, the name after `function`,
/// `task`, `property` and `sequence` is a function declaration (a return
/// type or `Class::` before it is a type), and the name after a data or net
/// type, a port direction or `parameter` is a variable declaration, as is
/// each name after a comma in the same list. A name followed by another name,
/// `#(` or `::` is a type: `fifo #(8) u_fifo (...)` and `my_t x;` declare
/// `u_fifo` and `x`. A name after `.` is a property, or a function when a
/// method call follows; `.port(sig)` connections stay properties.
pub fn mode(systemverilog~ : Bool = false) -> @syntax.Mode[State] {
  let name = if systemverilog { "systemverilog" } else { "verilog" }
  @syntax.Mode::new(name, initial=Code, tokenize_line=(line, state, sink) => {
    tokenize_line(line, state, sink, systemverilog)
  })
}

///|
/// The Verilog mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The SystemVerilog configuration, with its state erased.
pub let systemverilog_tokenizer : @syntax.Tokenizer = mode(systemverilog=true).tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `/* */`; `/**` opens a doc comment.
  Block(doc~ : Bool)
  /// Inside `(* *)`.
  Attribute
  /// Inside a `"` string whose line ended with a backslash.
  Str
  /// Inside a SystemVerilog `"""` string.
  LongStr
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
/// What a word is when no context overrides it.
priv enum Word {
  Plain
  /// A keyword; the `Expect` is what the next name means.
  Key(Expect)
  /// A keyword that leaves the current expectation alone (`signed`,
  /// `automatic`, `virtual`).
  Keep
  /// A built-in data or net type.
  BuiltinType
  /// `this` and `super`.
  BuiltinName
}

///|
/// What the next name means, from the tokens before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After a type or a direction: a name being declared.
  Declaration
  /// After `module`, `class` and the like.
  TypeName
  /// After `extends` and `implements`: a type, then a declaration.
  TypeRef
  /// After `function`, `task` and the like.
  FunctionName
  /// After a gate primitive (`and`, `nmos`): an instance name, when `(`
  /// or `[` follows it.
  Instance
}

///|
fn verilog_word(w : StringView) -> Word {
  match w {
    "module" | "macromodule" | "primitive" | "config" => Key(TypeName)
    "function" | "task" => Key(FunctionName)
    "input"
    | "output"
    | "inout"
    | "parameter"
    | "localparam"
    | "specparam"
    | "genvar" => Key(Declaration)
    "signed"
    | "unsigned"
    | "automatic"
    | "scalared"
    | "vectored"
    | "small"
    | "medium"
    | "large" => Keep
    "reg"
    | "integer"
    | "real"
    | "realtime"
    | "time"
    | "event"
    | "wire"
    | "tri"
    | "tri0"
    | "tri1"
    | "triand"
    | "trior"
    | "trireg"
    | "wand"
    | "wor"
    | "supply0"
    | "supply1"
    | "uwire" => BuiltinType
    "and"
    | "buf"
    | "bufif0"
    | "bufif1"
    | "cmos"
    | "nand"
    | "nmos"
    | "nor"
    | "not"
    | "notif0"
    | "notif1"
    | "or"
    | "pmos"
    | "pulldown"
    | "pullup"
    | "rcmos"
    | "rnmos"
    | "rpmos"
    | "rtran"
    | "rtranif0"
    | "rtranif1"
    | "tran"
    | "tranif0"
    | "tranif1"
    | "xnor"
    | "xor" => Key(Instance)
    "always"
    | "assign"
    | "begin"
    | "case"
    | "casex"
    | "casez"
    | "cell"
    | "deassign"
    | "default"
    | "defparam"
    | "design"
    | "disable"
    | "edge"
    | "else"
    | "end"
    | "endcase"
    | "endconfig"
    | "endfunction"
    | "endgenerate"
    | "endmodule"
    | "endprimitive"
    | "endspecify"
    | "endtable"
    | "endtask"
    | "for"
    | "force"
    | "forever"
    | "fork"
    | "generate"
    | "highz0"
    | "highz1"
    | "if"
    | "ifnone"
    | "incdir"
    | "include"
    | "initial"
    | "instance"
    | "join"
    | "liblist"
    | "library"
    | "negedge"
    | "noshowcancelled"
    | "posedge"
    | "pull0"
    | "pull1"
    | "pulsestyle_ondetect"
    | "pulsestyle_onevent"
    | "release"
    | "repeat"
    | "showcancelled"
    | "specify"
    | "strong0"
    | "strong1"
    | "table"
    | "use"
    | "wait"
    | "weak0"
    | "weak1"
    | "while" => Key(Nothing)
    _ => Plain
  }
}

///|
/// The words SystemVerilog adds to Verilog's.
fn systemverilog_word(w : StringView) -> Word {
  match w {
    "class" | "interface" | "package" | "program" | "checker" | "covergroup" =>
      Key(TypeName)
    "property" | "sequence" | "let" => Key(FunctionName)
    "ref" | "clocking" | "modport" | "constraint" => Key(Declaration)
    "extends" | "implements" => Key(TypeRef)
    "const"
    | "var"
    | "static"
    | "rand"
    | "randc"
    | "local"
    | "protected"
    | "virtual"
    | "pure"
    | "extern"
    | "typedef"
    | "struct"
    | "union"
    | "enum"
    | "packed"
    | "tagged"
    | "soft" => Keep
    "type" => Key(TypeName)
    "logic"
    | "bit"
    | "byte"
    | "shortint"
    | "int"
    | "longint"
    | "shortreal"
    | "string"
    | "chandle"
    | "void"
    | "interconnect" => BuiltinType
    "this" | "super" => BuiltinName
    "accept_on"
    | "alias"
    | "always_comb"
    | "always_ff"
    | "always_latch"
    | "assert"
    | "assume"
    | "before"
    | "bind"
    | "bins"
    | "binsof"
    | "break"
    | "context"
    | "continue"
    | "cover"
    | "coverpoint"
    | "cross"
    | "dist"
    | "do"
    | "endchecker"
    | "endclass"
    | "endclocking"
    | "endgroup"
    | "endinterface"
    | "endpackage"
    | "endprogram"
    | "endproperty"
    | "endsequence"
    | "eventually"
    | "expect"
    | "export"
    | "final"
    | "first_match"
    | "foreach"
    | "forkjoin"
    | "global"
    | "iff"
    | "ignore_bins"
    | "illegal_bins"
    | "implies"
    | "import"
    | "inside"
    | "intersect"
    | "join_any"
    | "join_none"
    | "matches"
    | "nettype"
    | "new"
    | "nexttime"
    | "null"
    | "priority"
    | "randcase"
    | "randsequence"
    | "reject_on"
    | "restrict"
    | "return"
    | "s_always"
    | "s_eventually"
    | "s_nexttime"
    | "s_until"
    | "s_until_with"
    | "solve"
    | "strong"
    | "sync_accept_on"
    | "sync_reject_on"
    | "throughout"
    | "timeprecision"
    | "timeunit"
    | "unique"
    | "unique0"
    | "until"
    | "until_with"
    | "untyped"
    | "wait_order"
    | "weak"
    | "wildcard"
    | "with"
    | "within" => Key(Nothing)
    _ => Plain
  }
}

///|
fn word(w : StringView, sv : Bool) -> Word {
  match verilog_word(w) {
    Plain if sv => systemverilog_word(w)
    other => other
  }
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
/// The last non-blank code unit before `pos`, or 0 at the start.
fn char_before(line : StringView, pos : Int32) -> UInt16 {
  let mut i = pos - 1
  while i >= 0 && line[i] is (' ' | '\t') {
    i -= 1
  }
  at(line, i)
}

///|
fn is_name_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$')
}

///|
/// Whether the next token after `end` is a name that is not a keyword, so
/// the name ending at `end` is the type of a declaration.
fn name_follows(line : StringView, end : Int32, sv : Bool) -> Bool {
  let i = skip_spaces(line, end)
  guard i > end && i < line.length() else { return false }
  match line[i] {
    'a'..<='z' | 'A'..<='Z' | '_' => {
      let mut j = i + 1
      while j < line.length() && is_name_char(line[j]) {
        j += 1
      }
      word(line[i:j], sv) is Plain
    }
    '\\' => i + 1 < line.length() && !(line[i + 1] is (' ' | '\t'))
    _ => false
  }
}

///|
/// The line-local context of a line being tokenized.
priv struct Context {
  /// What the next name at `expect_depth` means.
  mut expect : Expect
  mut expect_depth : Int32
  /// Brackets of all kinds open since the start of the line.
  mut depth : Int32
  /// The depth of the declaration list a comma continues, or -1.
  mut list : Int32
  /// The depth of a `typedef` whose `;` has not come yet, or -1: the name
  /// it declares is a type.
  mut typedef : Int32
  /// The depth of a `struct`, `union` or `enum` keyword whose `{ }` body
  /// is open, or -1.
  mut aggregate : Int32
  /// The token before is `virtual`.
  mut after_virtual : Bool
  /// The token before is a single `#`.
  mut after_hash : Bool
}

///|
fn Context::set(self : Context, expect : Expect) -> Unit {
  self.expect = expect
  self.expect_depth = self.depth
}

///|
/// Forget the expectation if it applies at the current depth.
fn Context::reset(self : Context) -> Unit {
  if self.depth == self.expect_depth {
    self.expect = Nothing
  }
}

///|
fn Context::start_list(self : Context) -> Unit {
  self.set(Declaration)
  self.list = self.depth
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
  sv : Bool,
) -> State {
  let n = line.length()
  let (start, state) = reopen(line, state, sink)
  guard state is Code else { return state }
  let cx : Context = {
    expect: Nothing,
    expect_depth: 0,
    depth: 0,
    list: -1,
    typedef: -1,
    aggregate: -1,
    after_virtual: false,
    after_hash: false,
  }
  let mut pos = start
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let after_hash = cx.after_hash
    let after_virtual = cx.after_virtual
    cx.after_hash = false
    cx.after_virtual = false
    lexmatch rest {
      (re"^//.*" as s, after=_) => {
        let tag = if s.has_prefix("///") { doc_comment } else { comment }
        sink.push(pos, n, tag)
        return Code
      }
      (re"^/\*\*/", after=_) => {
        sink.push(pos, pos + 4, comment)
        pos += 4
      }
      (re"^/\*", after=_) => {
        let doc = at(line, pos + 2) == '*'
        let (end, next) = block_body(line, pos, pos + 2, Block(doc~), sink)
        guard next is Code else { return next }
        pos = end
      }
      (re"^\(\*\)", after=_) => {
        // `@(*)`: an event control on everything read.
        sink.push(pos, pos + 1, punctuation)
        sink.push(pos + 1, pos + 2, operator)
        sink.push(pos + 2, pos + 3, punctuation)
        pos += 3
      }
      (re"^\(\*", after=_) => {
        if char_before(line, pos) == '@' {
          // `@(*` is an event control, not an attribute.
          sink.push(pos, pos + 1, punctuation)
          pos += 1
          cx.reset()
          cx.depth += 1
          continue
        }
        let (end, next) = block_body(line, pos, pos + 2, Attribute, sink)
        guard next is Code else { return next }
        pos = end
      }
      (re"^\"\"\"", after=_) => {
        if !sv {
          // Verilog has no `"""`: an empty string, then a string.
          sink.push(pos, pos + 2, string)
          pos += 2
          continue
        }
        sink.push(pos, pos + 3, string)
        let (end, next) = string_body(line, pos + 3, LongStr, sink)
        guard next is Code else { return next }
        pos = end
      }
      (re"^\"", after=_) => {
        sink.push(pos, pos + 1, string)
        let (end, next) = string_body(line, pos + 1, Str, sink)
        guard next is Code else { return next }
        pos = end
      }
      (re"^`[a-zA-Z_][a-zA-Z0-9_$]*" as s, after=_) => {
        let end = pos + s.length()
        sink.push(pos, end, meta)
        pos = directive(line, end, s[1:], sink)
      }
      (re"^`(?:`|\"|\\`\")?" as s, after=_) => {
        // `` `` `` pastes tokens, `` `" `` quotes in a macro body.
        sink.push(pos, pos + s.length(), meta)
        pos += s.length()
      }
      (re"^[$][a-zA-Z0-9_$]+" as s, after=_) => {
        sink.push(pos, pos + s.length(), meta)
        pos += s.length()
        cx.reset()
      }
      (
        re"^[0-9][0-9_]*[ \t]*'[sS]?[bBoOdDhH][ \t]*[0-9a-fA-FxXzZ?][0-9a-fA-FxXzZ?_]*" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
      }
      (
        re"^'[sS]?[bBoOdDhH][ \t]*[0-9a-fA-FxXzZ?][0-9a-fA-FxXzZ?_]*" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
      }
      (re"^'[01xXzZ]", after=_) => {
        // `'0`, `'1`, `'x`, `'z`: unbased unsized literals.
        if is_name_char(at(line, pos + 2)) {
          sink.push(pos, pos + 1, operator)
          pos += 1
          cx.reset()
          continue
        }
        sink.push(pos, pos + 2, number)
        pos += 2
      }
      (
        re"^[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9][0-9_]*)?" as s,
        after=_,
      ) => {
        let end = time_unit(line, pos + s.length())
        sink.push(pos, end, number)
        pos = end
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_$]*" as s, after=_) => {
        let end = pos + s.length()
        name(line, pos, end, word(s, sv), sv, cx, after_virtual, sink)
        pos = end
      }
      (re"^\\[^ \t]+" as s, after=_) => {
        // An escaped identifier ends at white space.
        let end = pos + s.length()
        name(line, pos, end, Plain, sv, cx, after_virtual, sink)
        pos = end
      }
      (re"^\\", after=_) => {
        // A macro body's line continuation.
        sink.push(pos, pos + 1, meta)
        pos += 1
      }
      (re"^(?:\+:|-:|:=|:/)", after=_) => {
        sink.push(pos, pos + 2, operator)
        pos += 2
        cx.reset()
      }
      (re"^::", after=_) => {
        sink.push(pos, pos + 2, punctuation)
        pos += 2
        if cx.expect == Declaration {
          cx.reset()
        }
      }
      (re"^##", after=_) => {
        sink.push(pos, pos + 2, operator)
        pos += 2
        cx.reset()
      }
      (re"^#", after=_) => {
        // A delay or a parameter list: `#5`, `#(8)`. The name after
        // `fifo #(8)` is still being declared.
        sink.push(pos, pos + 1, operator)
        pos += 1
        cx.after_hash = true
      }
      (re"^'", after=_) => {
        // A cast `int'(x)` or an assignment pattern `'{a, b}`.
        sink.push(pos, pos + 1, operator)
        pos += 1
        cx.reset()
      }
      (re"^[+\-*/%=<>!&|\^~?@]+" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        cx.reset()
      }
      (re"^:", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        cx.reset()
      }
      (re"^[(]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if !after_hash {
          cx.reset()
        }
        cx.depth += 1
      }
      (re"^[\[{]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        cx.depth += 1
      }
      (re"^[)\]}]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        // A bracket opened on an earlier line closes here: depth stays at 0
        // and never meets the -1 that marks an unset list, typedef or
        // aggregate.
        if cx.depth > 0 {
          cx.depth -= 1
        }
        if cx.depth < cx.expect_depth {
          cx.set(Nothing)
        }
        if cx.depth < cx.list {
          cx.list = -1
        }
        if c == '}' && cx.depth == cx.aggregate {
          // `struct { ... } name`
          cx.aggregate = -1
          cx.start_list()
        }
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if cx.depth == cx.list {
          cx.set(Declaration)
        } else {
          cx.reset()
        }
      }
      (re"^;", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        cx.set(Nothing)
        if cx.depth <= cx.list {
          cx.list = -1
        }
        if cx.depth <= cx.typedef {
          cx.typedef = -1
        }
        if cx.depth <= cx.aggregate {
          cx.aggregate = -1
        }
      }
      (re"^\.", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        // `virtual bus_if.mp vif` still declares `vif`.
        if cx.expect != Declaration {
          cx.reset()
        }
      }
      (re"^[$]", after=_) => {
        // The last index of a queue, `q[$]`, or an open range.
        sink.push(pos, pos + 1, operator)
        pos += 1
      }
      _ => pos += 1
    }
  }
  Code
}

///|
/// Style a name, a keyword or an escaped identifier at `pos..end`.
fn name(
  line : StringView,
  pos : Int32,
  end : Int32,
  w : Word,
  sv : Bool,
  cx : Context,
  after_virtual : Bool,
  sink : @syntax.TokenSink,
) -> Unit {
  let s = line[pos:end]
  if char_before(line, pos) == '.' {
    // `.port(sig)` in a connection list, or `obj.field` and `obj.method()`.
    let dot = {
      let mut i = pos - 1
      while line[i] != '.' {
        i -= 1
      }
      i
    }
    let before = char_before(line, dot)
    let call = !(before is ('(' | ',' | 0)) &&
      at(line, skip_spaces(line, end)) == '('
    sink.push(pos, end, if call { function } else { property })
    return
  }
  let applies = cx.depth == cx.expect_depth
  match w {
    Key(then) => {
      sink.push(pos, end, keyword)
      let then = if s == "interface" && after_virtual { TypeRef } else { then }
      match then {
        Declaration => cx.start_list()
        _ => cx.set(then)
      }
    }
    Keep => {
      sink.push(pos, end, keyword)
      match s {
        "typedef" => cx.typedef = cx.depth
        "struct" | "union" | "enum" => cx.aggregate = cx.depth
        "virtual" => cx.after_virtual = true
        _ => ()
      }
    }
    BuiltinType => {
      sink.push(pos, end, builtin_type)
      if !(applies && cx.expect is (FunctionName | Declaration)) {
        cx.start_list()
      }
    }
    BuiltinName => {
      sink.push(pos, end, builtin_variable)
      cx.reset()
    }
    Plain => {
      let next = skip_spaces(line, end)
      let scope = at(line, next) == ':' && at(line, next + 1) == ':'
      let parameters = at(line, next) == '#' && at(line, next + 1) != '#'
      let typed = scope || parameters || name_follows(line, end, sv)
      let expect = if applies { cx.expect } else { Nothing }
      let tag = match expect {
        TypeName => {
          cx.set(Nothing)
          type_.add(Declaration)
        }
        TypeRef => {
          cx.set(Declaration)
          type_
        }
        FunctionName if typed => type_
        FunctionName => {
          cx.set(Nothing)
          function.add(Declaration)
        }
        Instance if at(line, next) is ('(' | '[') => {
          cx.set(Nothing)
          variable.add(Declaration)
        }
        Declaration if typed => type_
        Declaration => {
          cx.set(Nothing)
          if cx.typedef == cx.depth {
            type_.add(Declaration)
          } else {
            variable.add(Declaration)
          }
        }
        Nothing | Instance if scope => type_
        Nothing | Instance if at(line, next) == '(' => function
        Nothing | Instance if typed => {
          cx.start_list()
          type_
        }
        Nothing | Instance => variable
      }
      sink.push(pos, end, tag)
    }
  }
}

///|
/// After a directive's name: style the macro name after `` `define``,
/// `` `ifdef`` and the like, and the `<file>` of `` `include``. Returns
/// where code resumes.
fn directive(
  line : StringView,
  end : Int32,
  directive : StringView,
  sink : @syntax.TokenSink,
) -> Int32 {
  let i = skip_spaces(line, end)
  guard i > end else { return end }
  let rest = line[i:]
  match directive {
    "define" | "ifdef" | "ifndef" | "elsif" | "undef" =>
      lexmatch rest {
        (re"^[a-zA-Z_][a-zA-Z0-9_$]*" as s, after=_) => {
          let tag = if directive == "define" {
            meta.add(Declaration)
          } else {
            meta
          }
          sink.push(i, i + s.length(), tag)
          i + s.length()
        }
        _ => end
      }
    "include" =>
      lexmatch rest {
        (re"^<[^>]*>?" as s, after=_) => {
          sink.push(i, i + s.length(), string)
          i + s.length()
        }
        _ => end
      }
    _ => end
  }
}

///|
/// Extend a number ending at `end` over a time unit: `10ns`, `1step`.
fn time_unit(line : StringView, end : Int32) -> Int32 {
  let rest = line[end:]
  lexmatch rest {
    (re"^(?:step|[munpf]?s)" as s, after=_) =>
      if is_name_char(at(line, end + s.length())) {
        end
      } else {
        end + s.length()
      }
    _ => end
  }
}

///|
/// Continue the construct open at the start of a line. Returns where code
/// resumes and the state, which is `Code` when the construct closed.
fn reopen(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  match state {
    Code => (0, Code)
    Block(..) | Attribute => block_body(line, 0, 0, state, sink)
    Str | LongStr => string_body(line, 0, state, sink)
  }
}

///|
/// Scan a comment or attribute from `from`, styling it from `start`, until
/// it closes.
fn block_body(
  line : StringView,
  start : Int32,
  from : Int32,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let (tag, close) : (@syntax.Tag, UInt16) = match state {
    Block(doc=true) => (doc_comment, '/')
    Attribute => (meta, ')')
    _ => (comment, '/')
  }
  for i = from; i + 1 < n; i = i + 1 {
    if line[i] == '*' && line[i + 1] == close {
      sink.push(start, i + 2, tag)
      return (i + 2, Code)
    }
  }
  sink.push(start, n, tag)
  (n, state)
}

///|
/// Scan a string body from `from` until it closes, styling escapes. A `"`
/// string ends at the end of a line unless a backslash continues it.
fn string_body(
  line : StringView,
  from : Int32,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    if c == '\\' {
      let size = lexmatch line[i:] {
        (re"^\\(?:[0-7]{1,3}|x[0-9a-fA-F]{1,2}|.)" as s, after=_) => s.length()
        _ => 1
      }
      sink.push(run, i, string)
      sink.push(i, i + size, escape)
      i += size
      run = i
      if i == n && size == 1 {
        // A backslash at the end of the line continues the string.
        return (n, state)
      }
      continue
    }
    if c == '"' {
      if state is LongStr {
        if at(line, i + 1) == '"' && at(line, i + 2) == '"' {
          sink.push(run, i + 3, string)
          return (i + 3, Code)
        }
      } else {
        sink.push(run, i + 1, string)
        return (i + 1, Code)
      }
    }
    i += 1
  }
  sink.push(run, n, string)
  match state {
    LongStr => (n, LongStr)
    _ => (n, Code)
  }
}
