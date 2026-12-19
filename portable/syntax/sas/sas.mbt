///|
/// SAS as a `Mode[State]`. SAS is a sequence of statements ending in `;`,
/// which may span lines, so the state records whether the next token starts
/// a statement, along with the constructs that span lines: `/* */`
/// comments, `* ... ;` comment statements and quoted strings.
///
/// The first word of a statement is its keyword (`data`, `set`, `if`,
/// `proc`, `run`) unless an `=` follows it, which makes the statement an
/// assignment. Words a statement keyword introduces are colored by it.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "sas",
    initial=Code({ start: true, options: false, expect: Nothing, }),
    tokenize_line~,
  )
}

///|
/// The SAS mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
pub enum State {
  /// Code.
  Code(Statement)
  /// A `/* */` comment, after which code resumes at `start`.
  BlockComment(Statement)
  /// A `*` or `%*` comment statement, which ends at `;`.
  StarComment
  /// A string that `quote` closes.
  Quoted(quote~ : Char, Statement)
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
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
/// Words that keep their meaning inside a statement, lowercased.
fn is_inner_keyword(word : String) -> Bool {
  word
  is ("then"
  | "else"
  | "do"
  | "end"
  | "to"
  | "by"
  | "while"
  | "until"
  | "over"
  | "of"
  | "as"
  | "from"
  | "where"
  | "on"
  | "into"
  | "select"
  | "when"
  | "otherwise")
}

///|
/// Comparison and logical operators written as words, lowercased.
fn is_word_operator(word : String) -> Bool {
  word
  is ("eq"
  | "ne"
  | "gt"
  | "lt"
  | "ge"
  | "le"
  | "in"
  | "and"
  | "or"
  | "not"
  | "eqt"
  | "net"
  | "gtt"
  | "ltt"
  | "get"
  | "let"
  | "min"
  | "max")
}

///|
/// Statements whose `name=` words are options.
fn takes_options(head : String) -> Bool {
  head
  is ("proc"
  | "data"
  | "set"
  | "merge"
  | "update"
  | "modify"
  | "libname"
  | "filename"
  | "options"
  | "option"
  | "ods"
  | "output"
  | "infile"
  | "file"
  | "by"
  | "model"
  | "tables"
  | "%macro")
}

///|
/// Macro statements, lowercased with their `%`.
fn is_macro_statement(word : String) -> Bool {
  word
  is ("%let"
  | "%put"
  | "%macro"
  | "%mend"
  | "%if"
  | "%then"
  | "%else"
  | "%do"
  | "%end"
  | "%to"
  | "%by"
  | "%while"
  | "%until"
  | "%global"
  | "%local"
  | "%return"
  | "%goto"
  | "%include"
  | "%abort"
  | "%syscall"
  | "%symdel"
  | "%window"
  | "%display"
  | "%copy"
  | "%input")
}

///|
/// Macro functions, lowercased with their `%`.
fn is_macro_function(word : String) -> Bool {
  word
  is ("%sysfunc"
  | "%qsysfunc"
  | "%eval"
  | "%sysevalf"
  | "%str"
  | "%nrstr"
  | "%quote"
  | "%nrquote"
  | "%bquote"
  | "%nrbquote"
  | "%superq"
  | "%unquote"
  | "%scan"
  | "%qscan"
  | "%substr"
  | "%qsubstr"
  | "%upcase"
  | "%qupcase"
  | "%lowcase"
  | "%length"
  | "%index"
  | "%symexist"
  | "%symglobl"
  | "%symlocal"
  | "%sysget"
  | "%sysprod")
}

///|
/// Where the statement being read stands, which a line break does not
/// change: `start` says the next token starts a statement, `options` that
/// the statement's keyword takes `name=` options, and `expect` what the
/// next name means.
#derive(Eq, Hash, Debug)
pub struct Statement {
  start : Bool
  options : Bool
  expect : Expect
}

///|
/// What the next name means, from the words before it in the statement.
#derive(Eq, Hash, Debug)
pub enum Expect {
  Nothing
  /// After `data`: the data sets being created.
  DataSets
  /// After `proc`: the procedure.
  Procedure
  /// After `%macro`: the macro being defined.
  MacroName
  /// After `%let`, `%global` and `%local`: macro variables being defined.
  MacroVariable
}

///|
/// Tokenize a `/* */` comment body from `at`. Returns where it closed.
fn block_comment(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  for i in at..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      sink.push(at, i + 2, comment)
      return Some(i + 2)
    }
  }
  sink.push(at, line.length(), comment)
  None
}

///|
/// Tokenize a comment statement from `at` through its `;`.
fn star_comment(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  for i in at..<line.length() {
    if line[i] == ';' {
      sink.push(at, i + 1, comment)
      return Some(i + 1)
    }
  }
  sink.push(at, line.length(), comment)
  None
}

///|
/// Tokenize string text from `at` through its closing `quote`; a doubled
/// quote is an escaped one, and `'...'d`, `'...'dt`, `'...'x` and the like
/// keep their suffix. Returns where it closed.
fn string_body(
  line : StringView,
  at : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> Int32? {
  let q = quote.to_int().to_uint16()
  for i = at; i < line.length(); {
    if line[i] == q {
      if i + 1 < line.length() && line[i + 1] == q {
        sink.push(i, i + 2, escape)
        continue i + 2
      }
      let end = lexmatch line[i + 1:] {
        (re"^(?:dt|[dtnxbDTNXB])" as s, after=rest) =>
          if rest is [] ||
            !(rest[0] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')) {
            i + 1 + s.length()
          } else {
            i + 1
          }
        _ => i + 1
      }
      sink.push(i, end, string)
      return Some(end)
    }
    sink.push(i, i + 1, string)
    continue i + 1
  }
  None
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut statement = false
  let mut options = false
  let mut expect = Nothing
  fn resume(context : Statement) {
    statement = context.start
    options = context.options
    expect = context.expect
  }

  fn here() -> Statement {
    { start: statement, options, expect, }
  }
  let mut first = 0
  match state {
    Code(context) => resume(context)
    BlockComment(context) => {
      resume(context)
      match block_comment(line, 0, sink) {
        Some(end) => first = end
        None => return state
      }
    }
    StarComment =>
      match star_comment(line, 0, sink) {
        Some(end) => {
          first = end
          statement = true
        }
        None => return state
      }
    Quoted(quote~, context) => {
      resume(context)
      match string_body(line, 0, quote, sink) {
        Some(end) => first = end
        None => return state
      }
    }
  }
  for at = first, view = line[first:] {
    // A comment statement, before `**` can match as an operator.
    if statement && view is (['*', ..] | ['%', '*', ..]) {
      match star_comment(line, at, sink) {
        Some(end) => continue end, line[end:]
        None => return StarComment
      }
    }
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^/[*]", after=_) => {
        // Search for the closer after `/*`, so `/*/` stays open.
        sink.push(at, at + 2, comment)
        match block_comment(line, at + 2, sink) {
          Some(end) => continue end, line[end:]
          None => return BlockComment(here())
        }
      }
      (re"^%?[*]", after=_) => {
        let size = if line[at] == '%' { 2 } else { 1 }
        sink.push(at, at + size, operator)
        continue at + size, view[size:]
      }
      (re"^[\"']", after=_) => {
        let quote = if line[at] == '"' { '"' } else { '\'' }
        sink.push(at, at + 1, string)
        statement = false
        match string_body(line, at + 1, quote, sink) {
          Some(end) => continue end, line[end:]
          None => return Quoted(quote~, here())
        }
      }
      (
        re"^(?:[0-9][0-9a-fA-F]*[xX]|[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?|\.[0-9]+(?:[eE][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        statement = false
        continue at + s.length(), rest
      }
      (re"^&+[A-Za-z_][A-Za-z0-9_]*\.?" as s, after=rest) => {
        let tag = match expect {
          MacroVariable => variable.add(Declaration)
          _ => variable
        }
        sink.push(at, at + s.length(), tag)
        statement = false
        continue at + s.length(), rest
      }
      (re"^%[A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        let word = s.to_owned().to_lower()
        if is_macro_statement(word) {
          sink.push(at, end, keyword)
          expect = match word {
            "%macro" => MacroName
            "%let" | "%global" | "%local" => MacroVariable
            _ => Nothing
          }
          if statement {
            options = takes_options(word)
          }
          // `%then` and `%else` begin a statement of their own.
          statement = word is ("%then" | "%else" | "%do")
        } else if is_macro_function(word) {
          sink.push(at, end, function.add(Builtin))
          statement = false
        } else {
          // A macro call.
          sink.push(at, end, function)
          statement = false
        }
        continue end, rest
      }
      (re"^\$[A-Za-z_][A-Za-z0-9_]*\.[0-9]*" as s, after=rest) => {
        // A character format: `$char10.`.
        sink.push(at, at + s.length(), type_)
        statement = false
        continue at + s.length(), rest
      }
      (re"^[A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        let word = s.to_owned().to_lower()
        let after = rest.trim_start(chars=" \t")
        let assigns = after is ['=', ..] && !(after is [_, '=', ..])
        if statement && !assigns && !(after is ['(', ..] && word.length() == 1) {
          sink.push(at, end, keyword)
          options = takes_options(word)
          expect = match word {
            "data" => DataSets
            "proc" => Procedure
            _ => Nothing
          }
          // `else` begins a statement.
          statement = word == "else"
          continue end, rest
        }
        statement = false
        // A format or informat: `date9.`, `best8.2`; but `work.out` is a
        // library and a data set.
        lexmatch rest {
          (re"^\.[0-9]*" as dot, after=tail) =>
            if !(tail is ['a'..<='z' | 'A'..<='Z' | '_' | '&', ..]) &&
              !(expect is DataSets) {
              let stop = end + dot.length()
              sink.push(at, stop, type_)
              continue stop, tail
            }
          _ => ()
        }
        let tag = if word is ("then" | "else") {
          statement = true
          keyword
        } else if is_inner_keyword(word) {
          keyword
        } else if is_word_operator(word) && !assigns && !(rest is ['.', ..]) {
          operator
        } else if word
          is ("_n_"
          | "_error_"
          | "_all_"
          | "_null_"
          | "_numeric_"
          | "_character_"
          | "_temporary_"
          | "_infile_"
          | "_last_") {
          variable.add(Builtin)
        } else if assigns && options {
          attribute
        } else {
          match expect {
            DataSets => variable.add(Declaration)
            Procedure => {
              expect = Nothing
              function.add(Builtin)
            }
            MacroName => {
              expect = Nothing
              function.add(Declaration)
            }
            MacroVariable => {
              expect = Nothing
              variable.add(Declaration)
            }
            Nothing => if after is ['(', ..] { function } else { variable }
          }
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^;", after=rest) => {
        sink.push(at, at + 1, punctuation)
        statement = true
        options = false
        expect = Nothing
        continue at + 1, rest
      }
      (re"^[(),.:]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if line[at] == '(' && expect is DataSets {
          // Data set options follow: `data out(keep=x);`.
          expect = Nothing
        }
        statement = false
        continue at + 1, rest
      }
      (
        re"^(?:[*][*]|[\|][\|]|[<>\^~¬]=|<>|[=<>+\-/\^~¬\|&!$])" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), operator)
        statement = false
        continue at + s.length(), rest
      }
      (re"^." as c, after=rest) => {
        statement = false
        continue at + c.utf16_len(), rest
      }
    }
  }
  Code(here())
}
