///|
/// mIRC scripting as a `Mode[State]`.
///
/// Block comments survive a line end; the state says whether one is open.
///
/// Within a line, commands and control words that start a statement are
/// keywords, `$identifiers`
/// are calls before `(` and values otherwise (built in when mIRC defines
/// them), `%variables` and `&binvars` are variables, and the name after
/// `alias` is a declaration. A command's `-switches` are attributes. Other
/// words are a command's text and stay plain.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("mirc", initial=Code, tokenize_line~)
}

///|
/// The mIRC mode with its state erased.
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
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
fn is_control(word : StringView) -> Bool {
  word
  is ("if"
  | "elseif"
  | "else"
  | "and"
  | "not"
  | "or"
  | "eq"
  | "ne"
  | "in"
  | "ni"
  | "for"
  | "foreach"
  | "while"
  | "switch")
}

///|
/// A comparison operator in a condition: `ison`, `isin`, `iswm`.
fn is_comparison(word : StringView) -> Bool {
  word
  is ("isalnum"
  | "isalpha"
  | "isaop"
  | "isavoice"
  | "isban"
  | "isbit"
  | "ischan"
  | "ishop"
  | "isignore"
  | "isin"
  | "isincs"
  | "isletter"
  | "islower"
  | "isnotify"
  | "isnum"
  | "ison"
  | "isop"
  | "isprotect"
  | "isreg"
  | "isupper"
  | "isvoice"
  | "iswm"
  | "iswmcs")
}

///|
/// What a word means from the token before it.
priv enum Expect {
  Nothing
  /// After `alias`: the alias's name.
  AliasName
  /// After a command: its switches.
  Switches
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  // At the start of a statement, where `;` starts a comment and a word
  // may be a command.
  let mut statement = true
  // The depth of parentheses, where a condition's operators are keywords.
  let mut depth = 0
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
        let start = statement
        statement = false
        if start && view is [';', ..] {
          sink.push(at, line.length(), comment)
          break state
        }
        lexmatch view {
          re"^$" => break state
          (re"^[ \t]+" as s, after=rest) => {
            statement = start
            continue at + s.length(), rest, state
          }
          (re"^/\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Comment
          }
          (
            re"^\$\$?(?:[a-zA-Z0-9_]+(?:\.[a-zA-Z0-9_]+)*|[!&?+~:])?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let builtin = is_builtin_identifier(s[1:].to_lower())
            let tag = match (rest is ['(', ..], builtin) {
              (true, true) => function.add(Builtin)
              (true, false) => function
              (false, true) => variable.add(Builtin)
              (false, false) => variable
            }
            sink.push(at, end, tag)
            expect = Nothing
            continue end, rest, state
          }
          (re"^[%&][^ \t,()]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            expect = Nothing
            continue end, rest, state
          }
          (re"^-[a-zA-Z]+" as s, after=rest) => {
            // A command's switches, such as the `-a` of `echo -a`.
            if expect is Switches {
              let end = at + s.length()
              sink.push(at, end, attribute)
              continue end, rest, state
            }
            sink.push(at, at + 1, operator)
            continue at + 1, view[1:], state
          }
          (re"^[0-9]+(?:\.[0-9]+)?" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, number)
            expect = Nothing
            continue end, rest, state
          }
          (re"^/?[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            let word = (if s is ['/', .. w] { w } else { s }).to_lower()
            if expect is AliasName {
              sink.push(at, end, function.add(Declaration))
              expect = Nothing
            } else if (start || depth > 0) && is_control(word) {
              sink.push(at, end, keyword)
              expect = Nothing
            } else if depth > 0 && is_comparison(word) {
              sink.push(at, end, keyword)
              expect = Nothing
            } else if start && (is_command(word) || word == "on") {
              sink.push(at, end, keyword)
              expect = match word {
                "alias" => AliasName
                "on" => Nothing
                _ => Switches
              }
            } else {
              expect = Nothing
            }
            continue end, rest, state
          }
          (re"^[{|]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            statement = true
            expect = Nothing
            continue at + 1, rest, state
          }
          (re"^[}\[\](),]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            match view[0] {
              '(' => depth += 1
              ')' => depth = if depth > 0 { depth - 1 } else { 0 }
              _ => ()
            }
            // `if (...) echo`: a command follows the condition, and a
            // statement such as `else` follows a block.
            statement = view[0] is (')' | '}') && depth == 0
            expect = Nothing
            continue at + 1, rest, state
          }
          (re"^(?:==|!=|<=|>=|&&|\|\||[+\-*&%=<>!?\^/])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            expect = Nothing
            continue end, rest, state
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest, state
        }
      }
    }
  }
}
