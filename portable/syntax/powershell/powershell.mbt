///|
/// PowerShell as a `Mode[State]`.
///
/// The state between lines is the construct left open at the end of a
/// line: a `<# #>` comment, a string (PowerShell strings may span lines), a
/// here-string, the code inside a double-quoted string's `$( )` with how
/// many parentheses are open inside it, or a command whose arguments go on
/// after a line-ending backtick.
///
/// Within a line, the mode tells a command's name from its arguments: the
/// first word of a pipeline element is a command (`function+builtin` for
/// well-known cmdlets and aliases), `-Name` after it is a parameter
/// (attribute), and bare words after it are plain argument text. `[Type]`
/// is a type, `[Name(...)]` an attribute (meta), `Key =` a hashtable key,
/// and a name after `.` or `::` a property or method. Keywords, operators
/// and cmdlet names are case-insensitive.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("powershell", initial=Code, tokenize_line~).with_folding([
    Brackets("{}[]"),
    BlockComments("<#", "#>", nested=false),
    LineComments("#", docs=None),
    Regions(prefix="", start="#region", end="#endregion"),
  ])
}

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// A command's arguments, continued after a line-ending backtick.
  Args
  /// Inside `<# #>`.
  Block
  /// Inside a string quoted with `quote`.
  Str(quote~ : UInt16)
  /// Inside a here-string opened with `@` and `quote`.
  Here(quote~ : UInt16)
  /// Inside the `$( )` of a double-quoted string (`here`: a here-string),
  /// with `parens` more parentheses open and `inner` open within it.
  Sub(here~ : Bool, parens~ : Int32, inner~ : State)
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
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
/// What follows a keyword.
priv enum Expect {
  Nothing
  /// After `function`, `filter` and `workflow`.
  FunctionName
  /// After `class` and `enum`.
  TypeName
  /// After a class's name, up to `{`: its base class and interfaces.
  BaseTypes
}

///|
/// The keywords, lowercase, and what follows each.
fn keyword_expect(word : String) -> Expect? {
  match word {
    "function" | "filter" | "workflow" | "configuration" => Some(FunctionName)
    "class" | "enum" => Some(TypeName)
    "begin"
    | "break"
    | "catch"
    | "continue"
    | "data"
    | "define"
    | "do"
    | "dynamicparam"
    | "else"
    | "elseif"
    | "end"
    | "exit"
    | "finally"
    | "for"
    | "foreach"
    | "from"
    | "hidden"
    | "if"
    | "in"
    | "inlinescript"
    | "parallel"
    | "param"
    | "process"
    | "return"
    | "sequence"
    | "static"
    | "switch"
    | "throw"
    | "trap"
    | "try"
    | "until"
    | "using"
    | "var"
    | "while" => Some(Nothing)
    _ => None
  }
}

///|
/// Operators spelled as words, lowercase without the dash.
fn is_word_operator(word : String) -> Bool {
  word
  is ("and"
  | "as"
  | "band"
  | "bnot"
  | "bor"
  | "bxor"
  | "ccontains"
  | "ceq"
  | "cge"
  | "cgt"
  | "cin"
  | "cle"
  | "clike"
  | "clt"
  | "cmatch"
  | "cne"
  | "cnotcontains"
  | "cnotin"
  | "cnotlike"
  | "cnotmatch"
  | "contains"
  | "creplace"
  | "csplit"
  | "eq"
  | "f"
  | "ge"
  | "gt"
  | "icontains"
  | "ieq"
  | "ige"
  | "igt"
  | "iin"
  | "ile"
  | "ilike"
  | "ilt"
  | "imatch"
  | "in"
  | "ine"
  | "inotcontains"
  | "inotin"
  | "inotlike"
  | "inotmatch"
  | "ireplace"
  | "is"
  | "isnot"
  | "isplit"
  | "join"
  | "le"
  | "like"
  | "lt"
  | "match"
  | "ne"
  | "not"
  | "notcontains"
  | "notin"
  | "notlike"
  | "notmatch"
  | "or"
  | "replace"
  | "shl"
  | "shr"
  | "split"
  | "xor")
}

///|
/// Type accelerators and primitive types, lowercase.
fn is_builtin_type(word : String) -> Bool {
  word
  is ("adsi"
  | "array"
  | "bigint"
  | "bool"
  | "byte"
  | "char"
  | "cultureinfo"
  | "datetime"
  | "decimal"
  | "double"
  | "float"
  | "guid"
  | "hashtable"
  | "int"
  | "int16"
  | "int32"
  | "int64"
  | "ipaddress"
  | "long"
  | "mailaddress"
  | "object"
  | "ordered"
  | "psobject"
  | "pscustomobject"
  | "pscredential"
  | "ref"
  | "regex"
  | "sbyte"
  | "scriptblock"
  | "securestring"
  | "short"
  | "single"
  | "string"
  | "switch"
  | "timespan"
  | "type"
  | "uint"
  | "uint16"
  | "uint32"
  | "uint64"
  | "ulong"
  | "uri"
  | "ushort"
  | "version"
  | "void"
  | "wmi"
  | "xml")
}

///|
/// Automatic and preference variables, lowercase without the `$`.
fn is_builtin_variable(word : String) -> Bool {
  word
  is ("_"
  | "args"
  | "consolefilename"
  | "confirmpreference"
  | "debugpreference"
  | "error"
  | "erroractionpreference"
  | "errorview"
  | "event"
  | "eventargs"
  | "eventsubscriber"
  | "executioncontext"
  | "foreach"
  | "formatenumerationlimit"
  | "home"
  | "host"
  | "informationpreference"
  | "input"
  | "iscoreclr"
  | "islinux"
  | "ismacos"
  | "iswindows"
  | "lastexitcode"
  | "matches"
  | "myinvocation"
  | "nestedpromptlevel"
  | "ofs"
  | "outputencoding"
  | "pid"
  | "profile"
  | "progresspreference"
  | "psboundparameters"
  | "pscmdlet"
  | "pscommandpath"
  | "psculture"
  | "psdefaultparametervalues"
  | "psedition"
  | "pshome"
  | "psitem"
  | "psscriptroot"
  | "pssenderinfo"
  | "psuiculture"
  | "psversiontable"
  | "pwd"
  | "sender"
  | "shellid"
  | "stacktrace"
  | "this"
  | "verbosepreference"
  | "warningpreference"
  | "whatifpreference")
}

///|
/// Well-known cmdlets and their standard aliases, lowercase.
let builtin_commands : Set[String] = Set::from_array([
  "add-computer", "add-content", "add-history", "add-member", "add-pssnapin", "add-type",
  "checkpoint-computer", "clear-content", "clear-eventlog", "clear-history", "clear-host",
  "clear-item", "clear-itemproperty", "clear-variable", "compare-object", "complete-transaction",
  "connect-pssession", "convert-path", "convertfrom-csv", "convertfrom-json", "convertfrom-securestring",
  "convertfrom-stringdata", "convertto-csv", "convertto-html", "convertto-json",
  "convertto-securestring", "convertto-xml", "copy-item", "copy-itemproperty", "debug-process",
  "disable-computerrestore", "disable-psbreakpoint", "disable-psremoting", "disable-pssessionconfiguration",
  "disconnect-pssession", "enable-computerrestore", "enable-psbreakpoint", "enable-psremoting",
  "enable-pssessionconfiguration", "enter-pssession", "exit-pssession", "export-alias",
  "export-clixml", "export-console", "export-counter", "export-csv", "export-formatdata",
  "export-modulemember", "export-pssession", "foreach-object", "format-custom", "format-list",
  "format-table", "format-wide", "get-acl", "get-alias", "get-authenticodesignature",
  "get-childitem", "get-command", "get-computerrestorepoint", "get-content", "get-controlpanelitem",
  "get-counter", "get-credential", "get-culture", "get-date", "get-event", "get-eventlog",
  "get-eventsubscriber", "get-executionpolicy", "get-formatdata", "get-help", "get-history",
  "get-host", "get-hotfix", "get-item", "get-itemproperty", "get-job", "get-location",
  "get-member", "get-module", "get-pfxcertificate", "get-process", "get-psbreakpoint",
  "get-pscallstack", "get-psdrive", "get-psprovider", "get-pssession", "get-pssessionconfiguration",
  "get-pssnapin", "get-random", "get-service", "get-tracesource", "get-transaction",
  "get-typedata", "get-uiculture", "get-unique", "get-variable", "get-verb", "get-winevent",
  "get-wmiobject", "group-object", "import-alias", "import-clixml", "import-counter",
  "import-csv", "import-localizeddata", "import-module", "import-pssession", "invoke-command",
  "invoke-expression", "invoke-history", "invoke-item", "invoke-restmethod", "invoke-webrequest",
  "invoke-wmimethod", "join-path", "limit-eventlog", "measure-command", "measure-object",
  "move-item", "move-itemproperty", "new-alias", "new-event", "new-eventlog", "new-item",
  "new-itemproperty", "new-module", "new-modulemanifest", "new-object", "new-psdrive",
  "new-pssession", "new-pssessionconfigurationfile", "new-pssessionoption", "new-pstransportoption",
  "new-service", "new-timespan", "new-variable", "new-webserviceproxy", "new-winevent",
  "out-default", "out-file", "out-gridview", "out-host", "out-null", "out-printer",
  "out-string", "pop-location", "push-location", "read-host", "receive-job", "receive-pssession",
  "register-engineevent", "register-objectevent", "register-pssessionconfiguration",
  "register-wmievent", "remove-computer", "remove-event", "remove-eventlog", "remove-item",
  "remove-itemproperty", "remove-job", "remove-module", "remove-psbreakpoint", "remove-psdrive",
  "remove-pssession", "remove-pssnapin", "remove-typedata", "remove-variable", "remove-wmiobject",
  "rename-computer", "rename-item", "rename-itemproperty", "reset-computermachinepassword",
  "resolve-path", "restart-computer", "restart-service", "restore-computer", "resume-job",
  "resume-service", "save-help", "select-object", "select-string", "select-xml",
  "send-mailmessage", "set-acl", "set-alias", "set-authenticodesignature", "set-content",
  "set-date", "set-executionpolicy", "set-item", "set-itemproperty", "set-location",
  "set-psbreakpoint", "set-psdebug", "set-pssessionconfiguration", "set-service",
  "set-strictmode", "set-tracesource", "set-variable", "set-wmiinstance", "show-command",
  "show-controlpanelitem", "show-eventlog", "sort-object", "split-path", "start-job",
  "start-process", "start-service", "start-sleep", "start-transaction", "start-transcript",
  "stop-computer", "stop-job", "stop-process", "stop-service", "stop-transcript",
  "suspend-job", "suspend-service", "tee-object", "test-computersecurechannel", "test-connection",
  "test-json", "test-modulemanifest", "test-path", "test-pssessionconfigurationfile",
  "trace-command", "unblock-file", "undo-transaction", "unregister-event", "unregister-pssessionconfiguration",
  "update-formatdata", "update-help", "update-list", "update-typedata", "use-transaction",
  "wait-event", "wait-job", "wait-process", "where-object", "write-debug", "write-error",
  "write-eventlog", "write-host", "write-information", "write-output", "write-progress",
  "write-verbose", "write-warning",
  // Aliases.
   "ac", "asnp", "cat", "cd", "chdir", "clc", "clear", "clhy", "cli", "clp", "cls",
  "clv", "cnsn", "compare", "copy", "cp", "cpi", "cpp", "cvpa", "dbp", "del", "diff",
  "dir", "dnsn", "ebp", "echo", "epal", "epcsv", "epsn", "erase", "etsn", "exsn",
  "fc", "fl", "ft", "fw", "gal", "gbp", "gc", "gci", "gcm", "gcs", "gdr", "ghy",
  "gi", "gjb", "gl", "gm", "gmo", "gp", "gps", "group", "gsn", "gsnp", "gsv", "gu",
  "gv", "gwmi", "h", "help", "history", "icm", "iex", "ihy", "ii", "ipal", "ipcsv",
  "ipmo", "ipsn", "irm", "ise", "iwmi", "iwr", "kill", "lp", "ls", "man", "md", "measure",
  "mi", "mkdir", "more", "mount", "move", "mp", "mv", "nal", "ndr", "ni", "nmo",
  "npssc", "nsn", "nv", "ogv", "oh", "popd", "ps", "pushd", "pwd", "r", "rbp", "rcjb",
  "rcsn", "rd", "rdr", "ren", "ri", "rjb", "rm", "rmdir", "rmo", "rni", "rnp", "rp",
  "rsn", "rsnp", "rujb", "rv", "rvpa", "rwmi", "sajb", "sal", "saps", "sasv", "sbp",
  "sc", "select", "set", "shcm", "si", "sl", "sleep", "sls", "sort", "sp", "spjb",
  "spps", "spsv", "start", "sujb", "sv", "swmi", "tee", "trcm", "type", "where",
  "wjb", "write",
])

///|
/// Where the scan is within a line.
priv enum Lex {
  InCode
  InBlock
  InStr(UInt16)
  InHere(UInt16)
}

///|
/// What an open bracket means for the code inside it.
#derive(Eq)
priv enum Role {
  Plain
  /// The arguments of an attribute, `[Parameter(Mandatory)]`.
  AttributeArgs
  /// The brackets of an attribute.
  Attribute
}

///|
/// A bracket open on this line, or a string's `$(` open at its start.
priv enum Frame {
  /// The `$(` of a double-quoted string (`here`: a here-string); `args` is
  /// whether the command around the string was taking arguments.
  Sub(here~ : Bool, args~ : Bool)
  /// A bracket closed by `close`; `args` is whether the command around it
  /// was taking arguments.
  Group(close~ : UInt16, role~ : Role, args~ : Bool)
}

///|
priv struct Ctx {
  line : StringView
  sink : @syntax.TokenSink
  frames : Array[Frame]
  mut lex : Lex
  /// The next word starts a command.
  mut command : Bool
  /// A command's arguments follow.
  mut args : Bool
  mut expect : Expect
  /// The previous token was `|`.
  mut after_pipe : Bool
  /// The previous token ended a type literal or attribute, so `[` starts
  /// another one.
  mut after_type : Bool
  /// The previous token was a line-ending backtick.
  mut continued : Bool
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
fn is_name_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// ASCII lowercase, for the case-insensitive word lists.
fn lower(s : StringView) -> String {
  let out = StringBuilder()
  for c in s {
    out.write_char(
      if c is ('A'..<='Z') {
        (c.to_int() + 32).unsafe_to_char()
      } else {
        c
      },
    )
  }
  out.to_string()
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let frames = []
  let (lex, args) = rebuild(state, frames)
  let ctx : Ctx = {
    line,
    sink,
    frames,
    lex,
    command: !args,
    args,
    expect: Nothing,
    after_pipe: false,
    after_type: false,
    continued: false,
  }
  let n = line.length()
  let mut pos = 0
  while pos < n {
    pos = match ctx.lex {
      InBlock => block_body(ctx, pos, pos)
      InStr(quote) => string_body(ctx, pos, quote)
      InHere(quote) => here_body(ctx, pos, quote)
      InCode => code_token(ctx, pos)
    }
  }
  finish(ctx)
}

///|
/// Push the frames of the `$(` open at the start of a line. Returns where
/// the scan resumes and whether a command's arguments continue.
fn rebuild(state : State, frames : Array[Frame]) -> (Lex, Bool) {
  match state {
    Code => (InCode, false)
    Args => (InCode, true)
    Block => (InBlock, false)
    Str(quote~) => (InStr(quote), false)
    Here(quote~) => (InHere(quote), false)
    Sub(here~, parens~, inner~) => {
      // Argument mode does not outlive a line, as for a plain string.
      frames.push(Sub(here~, args=false))
      for _ in 0..<parens {
        frames.push(Group(close=')', role=Plain, args=false))
      }
      rebuild(inner, frames)
    }
  }
}

///|
/// The state at the end of a line: only the `$(` frames and the
/// parentheses inside them outlive the line.
fn finish(ctx : Ctx) -> State {
  let mut state = match ctx.lex {
    InCode => if ctx.continued && ctx.args { Args } else { Code }
    InBlock => Block
    InStr(quote) => Str(quote~)
    InHere(quote) => Here(quote~)
  }
  let mut parens = 0
  let frames = ctx.frames
  for i = frames.length() - 1; i >= 0; i = i - 1 {
    match frames[i] {
      Group(close=')', ..) => parens += 1
      Group(..) => ()
      Sub(here~, ..) => {
        state = Sub(here~, parens~, inner=state)
        parens = 0
      }
    }
  }
  state
}

///|
/// Scan a `<# #>` comment from `from`, styling it from `start`.
fn block_body(ctx : Ctx, start : Int32, from : Int32) -> Int32 {
  let line = ctx.line
  let n = line.length()
  let mut i = from
  while i + 1 < n {
    if line[i] == '#' && line[i + 1] == '>' {
      ctx.sink.push(start, i + 2, comment)
      ctx.lex = InCode
      return i + 2
    }
    i += 1
  }
  ctx.sink.push(start, n, comment)
  ctx.lex = InBlock
  n
}

///|
/// Leave a string: what follows is an expression, not a command.
fn Ctx::after_value(self : Ctx) -> Unit {
  self.lex = InCode
  self.command = false
}

///|
/// Scan a string body from `from` up to its close, a `$( )`, or the end
/// of the line. Single-quoted strings double `''`; double-quoted strings
/// double `""`, escape with a backtick and expand `$name` and `$( )`.
fn string_body(ctx : Ctx, from : Int32, quote : UInt16) -> Int32 {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    if c == quote {
      if i + 1 < n && line[i + 1] == quote {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      sink.push(run, i + 1, string)
      ctx.after_value()
      return i + 1
    }
    if quote == '"' {
      if line[i] is ('`' | '$') {
        sink.push(run, i, string)
        run = i
      }
      match expand(ctx, i, false) {
        Some(end) => {
          // `expand` pushed its own tokens.
          if ctx.lex is InCode {
            return end
          }
          i = end
          run = i
          continue
        }
        None => ()
      }
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}

///|
/// Scan a here-string line from `from`. It closes at a line that starts
/// with the quote and `@`.
fn here_body(ctx : Ctx, from : Int32, quote : UInt16) -> Int32 {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  if from == 0 && n >= 2 && line[0] == quote && line[1] == '@' {
    sink.push(0, 2, string)
    ctx.after_value()
    return 2
  }
  let mut i = from
  let mut run = from
  while i < n {
    if quote == '"' {
      if line[i] is ('`' | '$') {
        sink.push(run, i, string)
        run = i
      }
      match expand(ctx, i, true) {
        Some(end) => {
          if ctx.lex is InCode {
            return end
          }
          i = end
          run = i
          continue
        }
        None => ()
      }
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}

///|
/// An expansion or escape at `i` in an expandable string: a backtick
/// escape, `$name`, `${name}` or `$(`, which switches to code. Pushes its
/// tokens and returns its end, or `None` when there is none at `i`.
fn expand(ctx : Ctx, i : Int32, here : Bool) -> Int32? {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  match line[i] {
    '`' => {
      let rest = line[i:]
      let size = lexmatch rest {
        (re"^`u[{][0-9a-fA-F]+[}]" as s, after=_) => s.length()
        _ => if i + 1 < n { 2 } else { 1 }
      }
      sink.push(i, i + size, escape)
      Some(i + size)
    }
    '$' => {
      guard i + 1 < n else { return None }
      if line[i + 1] == '(' {
        sink.push(i, i + 2, escape)
        ctx.frames.push(Sub(here~, args=ctx.args))
        ctx.lex = InCode
        ctx.command = true
        ctx.args = false
        ctx.expect = Nothing
        return Some(i + 2)
      }
      match variable_end(line, i) {
        Some(end) => {
          sink.push(i, end, variable_tag(line[i:end]))
          Some(end)
        }
        None => None
      }
    }
    _ => None
  }
}

///|
/// The end of a variable at `pos`, which holds `$` or `@`: `$name`,
/// `$scope:name`, `${any name}`, `$_`, `$$`, `$?` or `$^`.
fn variable_end(line : StringView, pos : Int32) -> Int32? {
  let rest = line[pos:]
  lexmatch rest {
    (re"^[$@][{][^}]*[}]?" as s, after=_) => Some(pos + s.length())
    (re"^[$@][a-zA-Z_][a-zA-Z0-9_]*(?::[a-zA-Z_][a-zA-Z0-9_]*)?" as s, after=_) =>
      Some(pos + s.length())
    (re"^[$][$?\^]", after=_) => Some(pos + 2)
    _ => None
  }
}

///|
/// The tag of the variable `v`, with its sigil.
fn variable_tag(v : StringView) -> @syntax.Tag {
  let name = lower(v[1:])
  match name {
    "true" | "false" | "null" => keyword
    "$" | "?" | "^" => builtin_variable
    _ if is_builtin_variable(name) => builtin_variable
    _ => variable
  }
}

///|
/// Open a bracket.
fn Ctx::open(self : Ctx, close : UInt16, role~ : Role = Plain) -> Unit {
  self.frames.push(Group(close~, role~, args=self.args))
}

///|
/// What a closing bracket closed.
priv enum Closed {
  /// The `$(` of a string; `true` for a here-string.
  Sub(Bool)
  /// A bracket with this role.
  Group(Role)
  /// Nothing open on this line.
  Unmatched
}

///|
/// Close the innermost bracket that `close` matches, restoring whether the
/// command around it was taking arguments.
fn Ctx::close(self : Ctx, close : UInt16) -> Closed {
  let frames = self.frames
  while frames.last() is Some(top) {
    match top {
      Sub(here~, args~) =>
        if close == ')' {
          ignore(frames.pop())
          self.args = args
          return Sub(here)
        } else {
          return Unmatched
        }
      Group(close=c, role~, args~) =>
        if c == close {
          ignore(frames.pop())
          self.args = args
          return Group(role)
        } else if c == '}' {
          // A brace is not closed by `)` or `]`.
          return Unmatched
        } else {
          ignore(frames.pop())
        }
    }
  }
  Unmatched
}

///|
/// The role of the innermost open bracket.
fn Ctx::role(self : Ctx) -> Role {
  match self.frames.last() {
    Some(Group(role~, ..)) => role
    _ => Plain
  }
}

///|
/// A new pipeline element or statement: the next word is a command.
fn Ctx::statement(self : Ctx) -> Unit {
  self.command = true
  self.args = false
  self.expect = Nothing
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
  let after_pipe = ctx.after_pipe
  let after_type = ctx.after_type
  ctx.after_pipe = false
  ctx.after_type = false
  ctx.continued = false
  let next : UInt16 = if pos + 1 < n { line[pos + 1] } else { 0 }
  // Member access: `$x.Name`, `(...).Name`, `[T]::Name`.
  let adjacent = pos > 0 &&
    (is_name_char(line[pos - 1]) || line[pos - 1] is (')' | ']' | '}'))
  if c == '.' && adjacent && next is ('a'..<='z' | 'A'..<='Z' | '_') {
    sink.push(pos, pos + 1, punctuation)
    return member_name(ctx, pos + 1)
  }
  if c == '[' &&
    (!adjacent || after_type) &&
    next is ('a'..<='z' | 'A'..<='Z' | '_') {
    return bracket_type(ctx, pos)
  }
  if c == '#' && is_requires(rest) && skip_spaces(line, 0) == pos {
    sink.push(pos, n, meta)
    return n
  }
  if after_pipe && c is ('%' | '?') && (next is (' ' | '\t' | '{') || next == 0) {
    // `| % { }` and `| ? { }`: ForEach-Object and Where-Object.
    sink.push(pos, pos + 1, builtin_function)
    ctx.command = false
    ctx.args = true
    return pos + 1
  }
  if ctx.command && c is ('.' | '\\' | '/' | '~') {
    // Dot-sourcing, `. script`, and a command given by its path.
    if c == '.' && next is (' ' | '\t') {
      sink.push(pos, pos + 1, operator)
      return pos + 1
    }
    lexmatch rest {
      (re"^(?:\.\.?|~)?[\\/][^ \t|;&(){}'\"`$,<>]*" as s, after=_) => {
        sink.push(pos, pos + s.length(), function)
        ctx.command = false
        ctx.args = true
        return pos + s.length()
      }
      _ => ()
    }
  }
  if ctx.args {
    // A native command's `--flag`.
    lexmatch rest {
      (re"^--[a-zA-Z_][a-zA-Z0-9_\-]*" as s, after=_) => {
        sink.push(pos, pos + s.length(), attribute)
        return pos + s.length()
      }
      _ => ()
    }
  }
  if ctx.args && !(c is ('-' | '[' | '@' | '#' | '=' | '!' | '.' | '0'..<='9')) {
    // A bare argument: plain text up to a delimiter.
    lexmatch rest {
      (re"^[^ \t|;&(){}'\"`$,<>]+" as s, after=_) => return pos + s.length()
      _ => ()
    }
  }
  lexmatch rest {
    (re"^<#", after=_) => block_body(ctx, pos, pos + 2)
    (re"^#.*", after=_) => {
      sink.push(pos, n, comment)
      n
    }
    (re"^@[\"'][ \t]*$", after=_) => {
      sink.push(pos, n, string)
      ctx.lex = InHere(line[pos + 1])
      n
    }
    (re"^[\"']", after=_) => {
      sink.push(pos, pos + 1, string)
      ctx.lex = InStr(c)
      ctx.command = false
      pos + 1
    }
    (re"^`", after=_) => {
      // An escape outside a string; at the end of a line, a continuation.
      let end = if pos + 1 < n { pos + 2 } else { pos + 1 }
      sink.push(pos, end, escape)
      ctx.continued = end == n
      end
    }
    (re"^[$@][(]", after=_) => {
      sink.push(pos, pos + 2, punctuation)
      ctx.open(')')
      ctx.statement()
      pos + 2
    }
    (re"^@[{]", after=_) => {
      sink.push(pos, pos + 2, punctuation)
      ctx.open('}')
      ctx.statement()
      pos + 2
    }
    (re"^[$@]", after=_) =>
      match variable_end(line, pos) {
        Some(end) => {
          sink.push(pos, end, variable_tag(line[pos:end]))
          ctx.command = false
          end
        }
        None => {
          sink.push(pos, pos + 1, operator)
          pos + 1
        }
      }
    (re"^::", after=_) => {
      sink.push(pos, pos + 2, punctuation)
      if pos + 2 < n && line[pos + 2] is ('a'..<='z' | 'A'..<='Z' | '_') {
        member_name(ctx, pos + 2)
      } else {
        pos + 2
      }
    }
    (re"^-[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
      let end = pos + s.length()
      if is_word_operator(lower(s[1:])) {
        sink.push(pos, end, operator)
        ctx.command = false
        ctx.args = false
      } else {
        sink.push(pos, end, attribute)
      }
      end
    }
    (re"^(?:[1-6*]>&[12]|[1-6*]>>?)" as s, after=_) => {
      sink.push(pos, pos + s.length(), operator)
      pos + s.length()
    }
    (
      re"^(?:0[xX][0-9a-fA-F]+|(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?)(?:[lLdDnN]|[uU][lLyYsS]?|[yYsS])?(?:[kKmMgGtTpP][bB])?" as s,
      after=_,
    ) => {
      let end = pos + s.length()
      if end < n && is_name_char(line[end]) {
        // Not a number after all: `7zip`.
        let mut i = end
        while i < n && (is_name_char(line[i]) || line[i] == '-') {
          i += 1
        }
        if ctx.command {
          sink.push(pos, i, function)
          ctx.command = false
          ctx.args = true
        }
        return i
      }
      sink.push(pos, end, number)
      ctx.command = false
      end
    }
    (
      re"^[a-zA-Z_][a-zA-Z0-9_]*(?:-[a-zA-Z0-9_]+)*(?::[a-zA-Z_][a-zA-Z0-9_\-]*)?" as s,
      after=_,
    ) => bare_word(ctx, pos, pos + s.length(), s, after_pipe)
    (re"^(?:&&|\|\|)", after=_) => {
      sink.push(pos, pos + 2, operator)
      ctx.statement()
      pos + 2
    }
    (re"^\|", after=_) => {
      sink.push(pos, pos + 1, operator)
      ctx.statement()
      ctx.after_pipe = true
      pos + 1
    }
    (re"^&", after=_) => {
      sink.push(pos, pos + 1, operator)
      ctx.statement()
      pos + 1
    }
    (re"^(?:\+\+|--|[+\-*/%]?=|\.\.|!|[+\-*/%<>])" as s, after=_) => {
      sink.push(pos, pos + s.length(), operator)
      if s.has_suffix("=") {
        ctx.statement()
      } else {
        ctx.command = false
      }
      pos + s.length()
    }
    (re"^[(]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.open(')')
      ctx.statement()
      pos + 1
    }
    (re"^[{]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.open('}')
      ctx.statement()
      pos + 1
    }
    (re"^\[", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.open(']')
      ctx.command = false
      ctx.args = false
      pos + 1
    }
    (re"^[)\]}]", after=_) => {
      let closed = ctx.close(c)
      match closed {
        Sub(here) => {
          sink.push(pos, pos + 1, escape)
          ctx.lex = if here { InHere('"') } else { InStr('"') }
        }
        _ => sink.push(pos, pos + 1, punctuation)
      }
      ctx.command = false
      ctx.after_type = closed is Group(Attribute)
      pos + 1
    }
    (re"^;", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      ctx.statement()
      pos + 1
    }
    (re"^[,.:]", after=_) => {
      sink.push(pos, pos + 1, punctuation)
      pos + 1
    }
    _ => pos + 1
  }
}

///|
/// A member name after `.` or `::`: a method when a call follows.
fn member_name(ctx : Ctx, pos : Int32) -> Int32 {
  let line = ctx.line
  let rest = line[pos:]
  lexmatch rest {
    (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
      let end = pos + s.length()
      let tag = if end < line.length() && line[end] == '(' {
        function
      } else {
        property
      }
      ctx.sink.push(pos, end, tag)
      ctx.command = false
      end
    }
    _ => pos
  }
}

///|
/// A `[` that starts a type literal, `[int]` or
/// `[System.Collections.Generic.List[string]]`, or an attribute,
/// `[Parameter(...)]`. Anything else is a plain bracket.
fn bracket_type(ctx : Ctx, pos : Int32) -> Int32 {
  let line = ctx.line
  let sink = ctx.sink
  let n = line.length()
  let name_end = {
    let mut i = pos + 1
    while i < n && (is_name_char(line[i]) || line[i] == '.') {
      i += 1
    }
    i
  }
  if name_end < n && line[name_end] == '(' {
    sink.push(pos, pos + 1, punctuation)
    sink.push(pos + 1, name_end, meta)
    sink.push(name_end, name_end + 1, punctuation)
    ctx.open(']', role=Attribute)
    ctx.open(')', role=AttributeArgs)
    ctx.command = false
    ctx.args = false
    return name_end + 1
  }
  // Find the closing bracket of a type literal.
  let mut depth = 0
  let mut end = -1
  for i in pos..<n {
    match line[i] {
      '[' => depth += 1
      ']' => {
        depth -= 1
        if depth == 0 {
          end = i + 1
          break
        }
      }
      'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '.' | ',' | ' ' | '`' => ()
      _ => break
    }
  }
  if end < 0 {
    sink.push(pos, pos + 1, punctuation)
    ctx.open(']')
    ctx.command = false
    ctx.args = false
    return pos + 1
  }
  let mut i = pos
  while i < end {
    let c = line[i]
    if c is ('[' | ']' | ',' | '.') {
      sink.push(i, i + 1, punctuation)
      i += 1
      continue
    }
    if is_name_char(c) {
      let start = i
      while i < end && (is_name_char(line[i]) || line[i] == '`') {
        i += 1
      }
      let dotted = start > 0 && line[start - 1] == '.'
      let tag = if i < end && line[i] == '.' {
        variable
      } else if !dotted && is_builtin_type(lower(line[start:i])) {
        builtin_type
      } else {
        type_
      }
      sink.push(start, i, tag)
      continue
    }
    i += 1
  }
  ctx.after_type = true
  ctx.command = false
  end
}

///|
/// A bare word at `start..end`: a hashtable key, a declared name, a
/// keyword, a command or a method call.
fn bare_word(
  ctx : Ctx,
  start : Int32,
  end : Int32,
  s : StringView,
  after_pipe : Bool,
) -> Int32 {
  let line = ctx.line
  let n = line.length()
  let push = (tag : @syntax.Tag) => ctx.sink.push(start, end, tag)
  let lw = lower(s)
  let after = skip_spaces(line, end)
  if (
      after < n &&
      line[after] == '=' &&
      !(after + 1 < n && line[after + 1] == '=')
    ) ||
    ctx.role() == AttributeArgs {
    // `@{ Key = 1 }` and `[Parameter(Mandatory, Position = 0)]`.
    push(property)
    ctx.command = false
    return end
  }
  match ctx.expect {
    FunctionName => {
      push(function.add(Declaration))
      ctx.expect = Nothing
      ctx.command = false
      return end
    }
    TypeName => {
      push(type_.add(Declaration))
      ctx.expect = BaseTypes
      ctx.command = false
      return end
    }
    BaseTypes => {
      push(type_)
      return end
    }
    Nothing => ()
  }
  if after_pipe && lw is ("foreach" | "where") {
    // The ForEach-Object and Where-Object aliases.
    push(builtin_function)
    ctx.command = false
    ctx.args = true
    return end
  }
  if keyword_expect(lw) is Some(then) {
    push(keyword)
    ctx.statement()
    ctx.expect = then
    return end
  }
  if end < n && line[end] == '(' {
    push(function)
    ctx.command = false
    return end
  }
  if ctx.command {
    push(
      if builtin_commands.contains(lw) {
        builtin_function
      } else {
        function
      },
    )
    ctx.command = false
    ctx.args = true
  }
  end
}

///|
/// Whether `rest` starts with the `#Requires` directive, in any case, as a
/// whole word.
fn is_requires(rest : StringView) -> Bool {
  lexmatch rest {
    (re"^#(?i:requires)(?:[ \t].*)?$", after=_) => true
    _ => false
  }
}
