///|
/// VBScript as a `Mode[Unit]`. No VBScript token survives a line end, so
/// every line starts in plain code.
///
/// `asp` adds the Classic ASP objects (`Response`, `Request`, `Server`,
/// `Session`, `Application`).
///
/// Keywords are case-insensitive. The name after `Class` is a type
/// declaration, after `Sub` and `Function` a function declaration (and
/// the names in its parentheses parameters), after `Property Get`, `Let`
/// and `Set` a property declaration, and after `Dim`, `ReDim`, `Const`,
/// `Private` and `Public` (and each name after a comma) a variable
/// declaration. Built-in
/// functions such as `MsgBox` are built-in functions, `vb` constants are
/// read-only built-ins, `WScript` and `Err` are built-in objects, a name
/// before `(` is a call and a name after `.` a property.
pub fn mode(asp~ : Bool = false) -> @syntax.Mode[Unit] {
  @syntax.Mode::new(if asp { "vbscript-asp" } else { "vbscript" }, initial=(), tokenize_line=(
    line,
    _,
    sink,
  ) => tokenize_line(line, sink, asp~))
}

///|
/// The VBScript mode with its state erased.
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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// What the next name means.
priv enum Expect {
  Nothing
  /// The name being declared, with its tag.
  Declare(@syntax.Tag)
  /// After `End` and `Exit`: the block keyword.
  Block
  /// After `Property`: `Get`, `Let` or `Set`, then the name.
  Accessor
}

///|
priv enum Word {
  Plain
  Key(Expect)
  WordOperator
  /// `Me`, and the built-in objects.
  BuiltinObject
  BuiltinConstant
  BuiltinFunction
}

///|
fn classify(w : String, asp : Bool) -> Word {
  match w {
    "class" => Key(Declare(type_.add(Declaration)))
    "sub" | "function" => Key(Declare(function.add(Declaration)))
    "property" => Key(Accessor)
    "dim" | "redim" | "const" | "private" | "public" =>
      Key(Declare(variable.add(Declaration)))
    "end" | "exit" => Key(Block)
    "and" | "or" | "not" | "xor" | "is" | "mod" | "eqv" | "imp" => WordOperator
    "me" | "wscript" | "err" | "debug" | "regexp" => BuiltinObject
    "server" | "response" | "request" | "session" | "application" if asp =>
      BuiltinObject
    "byref"
    | "byval"
    | "call"
    | "case"
    | "default"
    | "do"
    | "each"
    | "else"
    | "elseif"
    | "empty"
    | "erase"
    | "error"
    | "explicit"
    | "false"
    | "for"
    | "get"
    | "goto"
    | "if"
    | "in"
    | "let"
    | "loop"
    | "new"
    | "next"
    | "nothing"
    | "null"
    | "on"
    | "option"
    | "preserve"
    | "randomize"
    | "resume"
    | "select"
    | "set"
    | "step"
    | "stop"
    | "then"
    | "to"
    | "true"
    | "until"
    | "wend"
    | "while"
    | "with" => Key(Nothing)
    "vbblack"
    | "vbred"
    | "vbgreen"
    | "vbyellow"
    | "vbblue"
    | "vbmagenta"
    | "vbcyan"
    | "vbwhite"
    | "vbbinarycompare"
    | "vbtextcompare"
    | "vbsunday"
    | "vbmonday"
    | "vbtuesday"
    | "vbwednesday"
    | "vbthursday"
    | "vbfriday"
    | "vbsaturday"
    | "vbusesystemdayofweek"
    | "vbfirstjan1"
    | "vbfirstfourdays"
    | "vbfirstfullweek"
    | "vbgeneraldate"
    | "vblongdate"
    | "vbshortdate"
    | "vblongtime"
    | "vbshorttime"
    | "vbobjecterror"
    | "vbokonly"
    | "vbokcancel"
    | "vbabortretryignore"
    | "vbyesnocancel"
    | "vbyesno"
    | "vbretrycancel"
    | "vbcritical"
    | "vbquestion"
    | "vbexclamation"
    | "vbinformation"
    | "vbdefaultbutton1"
    | "vbdefaultbutton2"
    | "vbdefaultbutton3"
    | "vbdefaultbutton4"
    | "vbapplicationmodal"
    | "vbsystemmodal"
    | "vbok"
    | "vbcancel"
    | "vbabort"
    | "vbretry"
    | "vbignore"
    | "vbyes"
    | "vbno"
    | "vbcr"
    | "vbcrlf"
    | "vbformfeed"
    | "vblf"
    | "vbnewline"
    | "vbnullchar"
    | "vbnullstring"
    | "vbtab"
    | "vbverticaltab"
    | "vbusedefault"
    | "vbtrue"
    | "vbfalse"
    | "vbempty"
    | "vbnull"
    | "vbinteger"
    | "vblong"
    | "vbsingle"
    | "vbdouble"
    | "vbcurrency"
    | "vbdate"
    | "vbstring"
    | "vbobject"
    | "vberror"
    | "vbboolean"
    | "vbvariant"
    | "vbdataobject"
    | "vbdecimal"
    | "vbbyte"
    | "vbarray" => BuiltinConstant
    "abs"
    | "array"
    | "asc"
    | "atn"
    | "cbool"
    | "cbyte"
    | "ccur"
    | "cdate"
    | "cdbl"
    | "chr"
    | "cint"
    | "clng"
    | "cos"
    | "createobject"
    | "csng"
    | "cstr"
    | "date"
    | "dateadd"
    | "datediff"
    | "datepart"
    | "dateserial"
    | "datevalue"
    | "day"
    | "escape"
    | "eval"
    | "execute"
    | "exp"
    | "filter"
    | "fix"
    | "formatcurrency"
    | "formatdatetime"
    | "formatnumber"
    | "formatpercent"
    | "getlocale"
    | "getobject"
    | "getref"
    | "hex"
    | "hour"
    | "inputbox"
    | "instr"
    | "instrrev"
    | "int"
    | "isarray"
    | "isdate"
    | "isempty"
    | "isnull"
    | "isnumeric"
    | "isobject"
    | "join"
    | "lbound"
    | "lcase"
    | "left"
    | "len"
    | "loadpicture"
    | "log"
    | "ltrim"
    | "maths"
    | "mid"
    | "minute"
    | "month"
    | "monthname"
    | "msgbox"
    | "now"
    | "oct"
    | "replace"
    | "rgb"
    | "right"
    | "rnd"
    | "round"
    | "rtrim"
    | "scriptengine"
    | "scriptenginebuildversion"
    | "scriptenginemajorversion"
    | "scriptengineminorversion"
    | "second"
    | "setlocale"
    | "sgn"
    | "sin"
    | "space"
    | "split"
    | "sqr"
    | "strcomp"
    | "string"
    | "strreverse"
    | "tan"
    | "time"
    | "timer"
    | "timeserial"
    | "timevalue"
    | "trim"
    | "typename"
    | "ubound"
    | "ucase"
    | "unescape"
    | "vartype"
    | "weekday"
    | "weekdayname"
    | "year" => BuiltinFunction
    _ => Plain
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
fn tokenize_line(
  line : StringView,
  sink : @syntax.TokenSink,
  asp~ : Bool,
) -> Unit {
  let n = line.length()
  let mut pos = 0
  let mut expect = Nothing
  // In a `Dim` statement, or in the parameter list of a `Sub` or
  // `Function` (`params` is its parenthesis depth).
  let mut dim = false
  let mut params = 0
  let mut depth = 0
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    // `Rem` starts a comment only where a statement starts.
    if c is ('r' | 'R') && statement_position(line, pos) {
      lexmatch rest {
        (re"^(?i:rem)(?:[ \t].*)?$", after=_) => {
          sink.push(pos, n, comment)
          break
        }
        _ => ()
      }
    }
    lexmatch rest {
      (re"^'.*", after=_) => {
        sink.push(pos, n, comment)
        break
      }
      (re"^\"", after=_) => {
        // `""` is an escaped quote; a string ends at the line end.
        let mut run = pos
        let mut i = pos + 1
        while i < n {
          if line[i] == '"' {
            if i + 1 < n && line[i + 1] == '"' {
              sink.push(run, i, string)
              sink.push(i, i + 2, escape)
              i += 2
              run = i
              continue
            }
            i += 1
            break
          }
          i += 1
        }
        sink.push(run, i, string)
        pos = i
        expect = Nothing
        continue
      }
      (re"^&[hH][0-9a-fA-F]+|^&[oO][0-7]+" as s, after=_) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (re"^(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?" as s, after=_) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (re"^#[0-9][0-9/: \-]*(?:[aApP][mM])?#" as s, after=_) => {
        // A date literal.
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (re"^\[[^\]]*\]|^[a-zA-Z][a-zA-Z0-9_]*" as s, after=_) => {
        let end = pos + s.length()
        let after_dot = pos > 0 && line[pos - 1] == '.'
        let lower = s.to_owned().to_lower()
        let word = if after_dot || c == '[' {
          Plain
        } else {
          classify(lower, asp)
        }
        let next_at = skip_spaces(line, end)
        let next : UInt16 = if next_at < n { line[next_at] } else { 0 }
        match word {
          Key(then) => {
            sink.push(pos, end, keyword)
            if lower is ("dim" | "redim" | "const" | "private" | "public") {
              dim = true
            }
            expect = match (expect, then) {
              (Block, _) => Nothing
              (Accessor, _) => Declare(property.add(Declaration))
              (_, then) => then
            }
            pos = end
            continue
          }
          WordOperator => {
            sink.push(pos, end, operator)
            expect = Nothing
            pos = end
            continue
          }
          _ => ()
        }
        let tag = match (expect, word) {
          (Declare(tag), _) => {
            if tag == function.add(Declaration) && next == '(' {
              params = depth + 1
            }
            tag
          }
          (_, BuiltinObject) => variable.add(Builtin)
          (_, BuiltinConstant) => variable.add(Builtin).add(Readonly)
          (_, BuiltinFunction) => function.add(Builtin)
          _ if params > 0 && depth == params => variable.add(Declaration)
          _ if next == '(' => function
          _ if after_dot => property
          _ => variable
        }
        expect = Nothing
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^(?:<>|<=|>=|[+\-*/\\^&=<>])" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = if dim && depth == 0 {
          Declare(variable.add(Declaration))
        } else {
          Nothing
        }
        continue
      }
      (re"^[(]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        depth += 1
        expect = Nothing
        continue
      }
      (re"^[)]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if depth == params {
          params = 0
        }
        depth -= 1
        expect = Nothing
        continue
      }
      (re"^:", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        dim = false
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        continue
      }
    }
  }
}

///|
/// Whether `pos` starts a statement: only blanks or a `:` separator come
/// before it on the line.
fn statement_position(line : StringView, pos : Int32) -> Bool {
  let mut i = pos - 1
  while i >= 0 && line[i] is (' ' | '\t') {
    i -= 1
  }
  i < 0 || line[i] == ':'
}
