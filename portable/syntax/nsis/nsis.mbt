///|
/// NSIS, the Nullsoft Scriptable Install System, as a `Mode[State]`.
/// Instructions are case-insensitive.
///
/// Block comments survive a line end; the state says whether one is open.
///
/// The first word of a line is an instruction (`File`, `Section`) or a
/// compiler command (`!define`). The name a `Function`, `!macro`, `Var` or
/// `!define` introduces is a declaration, and the target of `Call` and
/// `!insertmacro` a function. Variables (`$0`, `$INSTDIR`, `${VER}`,
/// `$(Lang)`) are variables in strings too, and `$\n` is an escape.
/// LogicLib's `${If}` and its relatives are keywords.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("nsis", initial=Code, tokenize_line~)
}

///|
/// The NSIS mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  Comment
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
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
/// Variables NSIS defines: `$INSTDIR`, `$0`, `$R0`. `name` must be uppercase.
fn is_builtin_variable(name : StringView) -> Bool {
  match name {
    ['0'..<='9'] | ['R', '0'..<='9'] => true
    "INSTDIR"
    | "OUTDIR"
    | "CMDLINE"
    | "LANGUAGE"
    | "PROGRAMFILES"
    | "PROGRAMFILES32"
    | "PROGRAMFILES64"
    | "COMMONFILES"
    | "COMMONFILES32"
    | "COMMONFILES64"
    | "DESKTOP"
    | "EXEDIR"
    | "EXEFILE"
    | "EXEPATH"
    | "WINDIR"
    | "SYSDIR"
    | "TEMP"
    | "STARTMENU"
    | "SMPROGRAMS"
    | "SMSTARTUP"
    | "QUICKLAUNCH"
    | "DOCUMENTS"
    | "SENDTO"
    | "RECENT"
    | "FAVORITES"
    | "MUSIC"
    | "PICTURES"
    | "VIDEOS"
    | "NETHOOD"
    | "FONTS"
    | "TEMPLATES"
    | "APPDATA"
    | "LOCALAPPDATA"
    | "PRINTHOOD"
    | "INTERNET_CACHE"
    | "COOKIES"
    | "HISTORY"
    | "PROFILE"
    | "ADMINTOOLS"
    | "RESOURCES"
    | "RESOURCES_LOCALIZED"
    | "CDBURN_AREA"
    | "HWNDPARENT"
    | "PLUGINSDIR" => true
    _ => false
  }
}

///|
/// What the next bare word means, from the instruction that starts the line.
priv enum Expect {
  Nothing
  /// After `Function` or `!macro`.
  FunctionName
  /// After `Call` or `!insertmacro`.
  Callee
  /// After `Var`, `Section` or `!define`.
  Declared
}

///|
/// The tag of a variable reference that starts at `$` in `view`, and its
/// length; `None` when `$` starts none.
fn variable_reference(view : StringView) -> (@syntax.Tag, Int32)? {
  lexmatch view {
    (re"^\$[{][^}\"'` \t]+[}]" as s, after=_) => {
      let name = s[2:s.length() - 1].to_lower()
      let tag = if is_logic_macro(name) {
        keyword
      } else if is_library_macro(name) {
        function.add(Builtin)
      } else {
        variable
      }
      Some((tag, s.length()))
    }
    (re"^\$\([^)\"'` \t]+\)" as s, after=_) => Some((variable, s.length()))
    (re"^\$[a-zA-Z0-9_][a-zA-Z0-9_.]*" as s, after=_) => {
      let tag = if is_builtin_variable(s[1:].to_upper()) {
        variable.add(Builtin)
      } else {
        variable
      }
      Some((tag, s.length()))
    }
    _ => None
  }
}

///|
/// Write a string that opens with the quote at `start` and return its end.
fn quoted(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Int32 {
  let quote = line[start]
  let mut run = start
  for i = start + 1; i < line.length(); {
    let c = line[i]
    if c == quote {
      sink.push(run, i + 1, string)
      return i + 1
    }
    if c == '$' {
      if line[i:] is ['$', '\\', _, ..] || line[i:] is ['$', '$', ..] {
        let n = if line[i + 1] == '$' { 2 } else { 3 }
        sink.push(run, i, string)
        sink.push(i, i + n, escape)
        run = i + n
        continue i + n
      }
      if variable_reference(line[i:]) is Some((tag, n)) {
        sink.push(run, i, string)
        sink.push(i, i + n, tag)
        run = i + n
        continue i + n
      }
    }
    continue i + 1
  }
  sink.push(run, line.length(), string)
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  let mut first = true
  for at = 0, view = line, state = state {
    match state {
      Comment =>
        lexmatch view {
          re"^$" => break state
          (re"^\*/", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Code
          }
          (re"^(?:[^*]+|\*)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
        }
      Code => {
        let start = first
        first = false
        lexmatch view {
          re"^$" => break state
          (re"^[ \t]+" as s, after=rest) => {
            first = start
            continue at + s.length(), rest, state
          }
          (re"^[;#].*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
          (re"^/\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Comment
          }
          (re"^['\"`]", after=_) => {
            let end = quoted(line, at, sink)
            continue end, line[end:], state
          }
          (re"^\$", after=_) =>
            match variable_reference(view) {
              Some((tag, n)) => {
                sink.push(at, at + n, tag)
                if expect is Declared && tag == variable {
                  expect = Nothing
                }
                continue at + n, view[n:], state
              }
              None => continue at + 1, view[1:], state
            }
          (re"^![a-zA-Z]+" as s, after=rest) => {
            let end = at + s.length()
            let word = s[1:].to_lower()
            if is_directive(word) {
              sink.push(at, end, meta)
              expect = match word {
                "macro" => FunctionName
                "insertmacro" => Callee
                "define" => Declared
                _ => Nothing
              }
            } else {
              sink.push(at, at + 1, operator)
            }
            continue end, rest, state
          }
          // An option of an instruction: `/r`, `/o`, `/ONAME=`.
          (re"^/[a-zA-Z_]+=?" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, attribute)
            continue end, rest, state
          }
          (
            re"^[+\-]?(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          (re"^[a-zA-Z_.][a-zA-Z0-9_.\-]*" as s, after=rest) => {
            let end = at + s.length()
            let word = s.to_lower()
            if start && is_instruction(word) {
              sink.push(at, end, keyword)
              expect = match word {
                "function" => FunctionName
                "call" | "getfunctionaddress" => Callee
                "var" | "section" | "sectiongroup" => Declared
                _ => Nothing
              }
              continue end, rest, state
            }
            match expect {
              FunctionName => sink.push(at, end, function.add(Declaration))
              Callee => sink.push(at, end, function)
              Declared => sink.push(at, end, variable.add(Declaration))
              Nothing if is_constant(word) => sink.push(at, end, constant)
              Nothing => ()
            }
            expect = Nothing
            continue end, rest, state
          }
          (re"^(?:==|!=|<=|>=|<>|&&|\|\||[\-+*/=<>!&|\^%~])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            continue end, rest, state
          }
          (re"^[(){}\[\],:]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest, state
        }
      }
    }
  }
}
