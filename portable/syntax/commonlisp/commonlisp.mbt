///|
/// Common Lisp as a `Mode[State]`. A string and a nested `#| |#` comment
/// can span lines; the state says which is open and how deep.
///
/// Within a line: the symbol after `(` is a call, styled as a keyword for
/// special operators and standard macros and as a function otherwise; the
/// name `defun`, `defvar`, `defclass` and their kin define is a
/// declaration, and the parameters and bindings of `defun`, `lambda` and
/// `let` are not calls; standard functions are built in. `:keywords` and
/// quoted symbols are read-only variables, `nil` and `t` are keywords,
/// `&rest` and its kin are keywords, `#'f` names a function, `#\c` is a
/// character and `#+feature` is meta.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("commonlisp", initial=Code, tokenize_line~).with_folding([
    Brackets("(){}[]"),
    BlockComments("#|", "|#", nested=true),
    LineComments(";", docs=None),
  ])
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a string.
  Text
  /// Inside a `#| |#` comment, this many levels deep.
  Block(Int32)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
fn is_symbol_char(c : Char) -> Bool {
  !(c is (' ' | '\t' | '(' | ')' | '"' | ';' | '\'' | '`' | ','))
}

///|
/// Scan a string from `at` to its closing quote. Returns where the code
/// resumes and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let end = if i + 1 < n { i + 2 } else { n }
      sink.push(i, end, escape)
      i = end
      continue
    }
    sink.push(i, i + 1, string)
    i += 1
    if line[i - 1] == '"' {
      return (i, true)
    }
  }
  (n, false)
}

///|
/// Scan a `#| |#` comment from `at`, `depth` levels deep.
fn block(
  line : StringView,
  at : Int32,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '#' && i + 1 < n && line[i + 1] == '|' {
      depth += 1
      i += 2
    } else if line[i] == '|' && i + 1 < n && line[i + 1] == '#' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, comment)
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, comment)
  (n, Block(depth))
}

///|
/// The list a form opens next.
priv enum Binds {
  Nothing
  /// A `lambda`'s parameters.
  Parameters
  /// A `let`'s bindings.
  Bindings
}

///|
fn binds(word : StringView) -> Binds {
  match word {
    "lambda" | "destructuring-bind" | "multiple-value-bind" => Parameters
    "let"
    | "let*"
    | "flet"
    | "labels"
    | "macrolet"
    | "symbol-macrolet"
    | "do"
    | "do*" => Bindings
    _ => Nothing
  }
}

///|
/// What a definition form defines.
fn declares(word : StringView) -> @syntax.Tag? {
  match word {
    "defun"
    | "defmacro"
    | "defgeneric"
    | "defmethod"
    | "define-compiler-macro" => Some(function.add(Declaration))
    "defvar" | "defparameter" => Some(variable.add(Declaration))
    "defconstant" => Some(variable.add(Declaration).add(Readonly))
    "defclass" | "defstruct" | "deftype" | "define-condition" =>
      Some(type_.add(Declaration))
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Text =>
      match quoted(line, 0, sink) {
        (end, true) => end
        _ => return Text
      }
    Block(depth) =>
      match block(line, 0, depth, sink) {
        (end, Code) => end
        (_, next) => return next
      }
  }
  // The token before was an opening bracket: the next symbol is called.
  let mut head = false
  // What the definition form before defines.
  let mut declaring : @syntax.Tag? = None
  // The token before was a quote: the next symbol is data.
  let mut quote = false
  // Brackets open on this line, counted from its start.
  let mut depth = 0
  // A `lambda` or `let` form waits for its parameter or binding list.
  let mut pending : Binds = Nothing
  // The depth of the open parameter list or `let` binding list.
  let mut bindings : Int32? = None
  // `#'` named a function.
  let mut function_ref = false
  // The depth of a quoted list: inside it, symbols are data.
  let mut data : Int32? = None
  for at = start, view = line[start:] {
    let called = head
    head = false
    let defining = declaring
    declaring = None
    let quoted_symbol = quote
    quote = false
    let named_function = function_ref
    function_ref = false
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => {
        head = called
        declaring = defining
        continue at + s.length(), rest
      }
      (re"^;.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^#\|", after=_) => {
        let (end, next) = block(line, at, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, closed) = quoted(line, at + 1, sink)
        guard closed else { return Text }
        continue end, line[end:]
      }
      (re"^[(\[]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        if quoted_symbol && data is None {
          data = Some(depth)
        }
        head = data is None
        match pending {
          Parameters | Bindings => {
            head = false
            bindings = Some(depth)
            pending = Nothing
          }
          Nothing =>
            // Each binding of a `let`, or a parameter with a default,
            // starts with the name it binds.
            if bindings is Some(b) && depth == b + 1 {
              head = false
              declaring = Some(variable.add(Declaration))
            }
        }
        continue at + 1, rest
      }
      (re"^#[(]", after=rest) => {
        sink.push(at, at + 1, meta)
        sink.push(at + 1, at + 2, punctuation)
        depth += 1
        continue at + 2, rest
      }
      (re"^#'", after=rest) => {
        sink.push(at, at + 2, meta)
        function_ref = true
        continue at + 2, rest
      }
      (re"^#[+\-](?::?[a-zA-Z0-9_\-]+)?" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (re"^[)\]]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth -= 1
        if bindings is Some(b) && depth < b {
          bindings = None
        }
        if data is Some(d) && depth < d {
          data = None
        }
        pending = Nothing
        continue at + 1, rest
      }
      (re"^(?:,@|[',`])" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        quote = s == "'"
        continue end, rest
      }
      (re"^#\\(?:[a-zA-Z][a-zA-Z0-9_\-]*|.)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, string)
        continue end, rest
      }
      (
        re"^(?:#[xX][+\-]?[0-9a-fA-F]+(?:/[0-9a-fA-F]+)?|#[bB][+\-]?[01]+(?:/[01]+)?|#[oO][+\-]?[0-7]+(?:/[0-7]+)?|#[0-9]+[rR][+\-]?[0-9a-zA-Z]+)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (
        re"^[+\-]?(?:[0-9]+(?:/[0-9]+|\.[0-9]*)?|\.[0-9]+)(?:[eEsSfFdDlL][+\-]?[0-9]+)?" as s,
        after=rest,
      ) =>
        // `1+` is a symbol.
        if !(rest is [c, ..] && is_symbol_char(c)) {
          let end = at + s.length()
          sink.push(at, end, number)
          continue end, rest
        }
      (re"^\|[^|]*\|" as s, after=rest) => {
        let end = at + s.length()
        let tag = if quoted_symbol || data is Some(_) {
          variable.add(Readonly)
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      _ => ()
    }
    // A symbol.
    lexmatch view with longest {
      (
        re"^(?:[a-zA-Z0-9!$%&*+\-./:<=>?@\^_~\[\]{}\u{a1}-\u{10ffff}]|\\.)+" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        let tag = if s is ("nil" | "t") || s[0] == '&' {
          keyword
        } else if s[0] == ':' || quoted_symbol || data is Some(_) {
          variable.add(Readonly)
        } else if defining is Some(tag) {
          // A function's parameters follow its name.
          if tag == function.add(Declaration) {
            pending = Parameters
          }
          tag
        } else if named_function {
          if builtin_word(s) {
            function.add(Builtin)
          } else {
            function
          }
        } else if called && keyword_word(s) {
          declaring = declares(s)
          pending = binds(s)
          keyword
        } else if bindings is Some(b) && depth == b {
          variable.add(Declaration)
        } else if called && builtin_word(s) {
          function.add(Builtin)
        } else if called {
          function
        } else if builtin_word(s) {
          variable.add(Builtin)
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
      _ => break
    }
  }
  Code
}
