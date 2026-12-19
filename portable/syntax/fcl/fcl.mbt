///|
/// FCL, the Fuzzy Control Language of IEC 61131-7, as a `Mode[State]`.
/// FCL is case-insensitive.
///
/// Block comments, `(* ... *)` or `/* ... */`, survive a line end; the state
/// says whether one is open.
///
/// Within a line, the name after `FUNCTION_BLOCK` is a type declaration,
/// the names after `TERM` and `RULEBLOCK` and a name before `:` in a `VAR`
/// block are variable declarations.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("fcl", initial=Code, tokenize_line~)
}

///|
/// The FCL mode with its state erased.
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
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// What the next name means.
priv enum Expect {
  Nothing
  /// After `FUNCTION_BLOCK`.
  BlockName
  /// After `TERM` or `RULEBLOCK`.
  Defined
}

///|
/// The tag of a word, from its lowercase form, and what it makes the next
/// name mean; `None` for a word not in the vocabulary.
fn word_tag(word : StringView) -> (@syntax.Tag, Expect)? {
  match word {
    "function_block" => Some((keyword, BlockName))
    "term" | "ruleblock" => Some((keyword, Defined))
    "end_function_block"
    | "var_input"
    | "var_output"
    | "var"
    | "end_var"
    | "fuzzify"
    | "end_fuzzify"
    | "defuzzify"
    | "end_defuzzify"
    | "end_ruleblock"
    | "method"
    | "accu"
    | "act"
    | "rule"
    | "if"
    | "then"
    | "is"
    | "and"
    | "or"
    | "not"
    | "with"
    | "default"
    | "range"
    | "nc"
    | "true"
    | "false" => Some((keyword, Nothing))
    "real" => Some((type_.add(Builtin), Nothing))
    // Defuzzification, accumulation and activation methods.
    "nan"
    | "min"
    | "max"
    | "cog"
    | "cogs"
    | "coa"
    | "boa"
    | "lm"
    | "rm"
    | "mm"
    | "prod"
    | "bdif"
    | "asum"
    | "bsum"
    | "nsum" => Some((constant, Nothing))
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  for at = 0, view = line, state = state {
    match state {
      Comment =>
        lexmatch view {
          re"^$" => break state
          (re"^\*[/)]", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Code
          }
          (re"^(?:[^*]+|\*)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
        }
      Code =>
        lexmatch view {
          re"^$" => break state
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, state
          (re"^//.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
          (re"^[/(]\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Comment
          }
          (
            re"^(?:0[xX][0-9a-fA-F]+|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?)" as s,
            after=rest,
          ) => {
            // `0..10` is a range: the number stops before `..`.
            let size = if s is [.., '.'] && rest is ['.', ..] {
              s.length() - 1
            } else {
              s.length()
            }
            let end = at + size
            sink.push(at, end, number)
            continue end, line[end:], state
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            match word_tag(s.to_lower()) {
              Some((tag, next)) => {
                sink.push(at, end, tag)
                expect = next
              }
              None => {
                let declared = lexmatch rest {
                  (re"^[ \t]*:[^=]", after=_) => true
                  _ => false
                }
                let tag = match expect {
                  BlockName => type_.add(Declaration)
                  Defined => variable.add(Declaration)
                  Nothing if declared => variable.add(Declaration)
                  Nothing => variable
                }
                sink.push(at, end, tag)
                expect = Nothing
              }
            }
            continue end, rest, state
          }
          (re"^(?::=|\.\.|[+\-*&\^%:=<>!|/])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            continue end, rest, state
          }
          (re"^[(),;]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, invalid)
            continue end, rest, state
          }
        }
    }
  }
}
