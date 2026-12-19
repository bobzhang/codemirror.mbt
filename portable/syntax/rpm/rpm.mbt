///|
/// RPM spec files as a `Mode[State]`.
///
/// A spec file is a preamble of `Tag: value` lines, then sections opened by
/// `%description`, `%prep`, `%build`, `%files`, `%changelog` and the like,
/// each a heading. Lines mean different things in different sections, so
/// the state is the section the next line is in. Conditionals and macro
/// definitions may appear anywhere and are keywords; macro expansions
/// (`%name`, `%{name}`, `%{?name:...}`, `%(...)`) are variables, and so are
/// shell variables in scripts.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("rpm", initial=Preamble, tokenize_line~)
}

///|
/// The RPM spec mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The section the next line is in.
#derive(Eq, Hash, Debug)
enum State {
  /// `Tag: value` lines, at the top and after `%package`.
  Preamble
  /// Free text: `%description`.
  Description
  /// A shell script: `%prep`, `%build`, `%install`, `%post` and the like.
  Script
  /// A file list: `%files`.
  Files
  /// `%changelog` entries.
  Changelog
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let declaration : @syntax.Tag = @syntax.Tag::new(Variable).add(Declaration)

///|
let constant : @syntax.Tag = @syntax.Tag::new(Variable)
  .add(Readonly)
  .add(Builtin)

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
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
/// The section a `%name` at the start of a line opens, if it is one.
fn section(name : StringView) -> State? {
  match name {
    "package" => Some(Preamble)
    "description" => Some(Description)
    "files" | "sourcelist" | "patchlist" => Some(Files)
    "changelog" => Some(Changelog)
    "prep"
    | "conf"
    | "generate_buildrequires"
    | "build"
    | "install"
    | "check"
    | "clean"
    | "pre"
    | "post"
    | "preun"
    | "postun"
    | "pretrans"
    | "posttrans"
    | "preuntrans"
    | "postuntrans"
    | "verifyscript"
    | "triggerprein"
    | "triggerin"
    | "triggerun"
    | "triggerpostun"
    | "filetriggerin"
    | "filetriggerun"
    | "filetriggerpostun"
    | "transfiletriggerin"
    | "transfiletriggerun"
    | "transfiletriggerpostun" => Some(Script)
    _ => None
  }
}

///|
/// What follows a conditional: `%if` takes an expression, `%ifarch` and
/// `%ifos` take names, `%else` and `%endif` take nothing.
priv enum Conditional {
  Expression
  Names
  Bare
}

///|
fn conditional(name : StringView) -> Conditional? {
  match name {
    "if" | "elif" => Some(Expression)
    "ifarch" | "ifnarch" | "elifarch" | "ifos" | "ifnos" | "elifos" =>
      Some(Names)
    "else" | "endif" => Some(Bare)
    _ => None
  }
}

///|
/// Built-in macros that are directives rather than expansions: file
/// attributes in `%files`, and the ones that define or load macros.
fn is_directive(name : StringView) -> Bool {
  name
  is ("attr"
  | "defattr"
  | "dir"
  | "doc"
  | "docdir"
  | "config"
  | "license"
  | "ghost"
  | "verify"
  | "exclude"
  | "lang"
  | "caps"
  | "artifact"
  | "readme"
  | "missingok"
  | "noreplace"
  | "include"
  | "dnl")
}

///|
/// The tags whose value is a list of architectures.
fn is_architecture_tag(name : StringView) -> Bool {
  name.to_lower()
  is ("buildarch"
  | "buildarchitectures"
  | "exclusivearch"
  | "excludearch"
  | "exclusiveos"
  | "excludeos")
}

///|
/// The tags whose value is a dependency list or a version, where
/// comparison operators and version numbers mean something.
fn is_expression_tag(name : StringView) -> Bool {
  name.to_lower()
  is ("requires"
  | "buildrequires"
  | "provides"
  | "conflicts"
  | "buildconflicts"
  | "obsoletes"
  | "recommends"
  | "suggests"
  | "supplements"
  | "enhances"
  | "prereq"
  | "orderwithrequires"
  | "version"
  | "release"
  | "epoch")
}

///|
/// The end of the bracketed text opened at `from` by `open` and closed by
/// `close`, nesting included, or the end of the line when it does not close.
fn balanced_end(
  line : StringView,
  from : Int32,
  open : UInt16,
  close : UInt16,
) -> Int32 {
  let mut depth = 0
  for i in from..<line.length() {
    if line[i] == open {
      depth += 1
    } else if line[i] == close {
      depth -= 1
      if depth == 0 {
        return i + 1
      }
    }
  }
  line.length()
}

///|
/// The end of the macro expansion at `at` (which holds `%`): `%{...}`,
/// `%(...)`, `%[...]`, `%name`, `%1`, `%*` or `%#`. `%%` is not one.
fn macro_end(line : StringView, at : Int32) -> Int32? {
  lexmatch line[at:] {
    (re"^%[?!]*[A-Za-z_][A-Za-z0-9_]*" as s, after=_) => Some(at + s.length())
    (re"^%(?:[0-9]+|[*][*]?|#)" as s, after=_) => Some(at + s.length())
    (re"^%[{]", after=_) => Some(balanced_end(line, at + 1, '{', '}'))
    (re"^%\(", after=_) => Some(balanced_end(line, at + 1, '(', ')'))
    (re"^%\[", after=_) => Some(balanced_end(line, at + 1, '[', ']'))
    _ => None
  }
}

///|
/// How the words of a stretch of a line are read.
priv struct Context {
  /// Shell variables and `#` comments, as in a script.
  shell : Bool
  /// Comparison operators, quoted strings and numbers, as in a condition
  /// or a dependency list.
  expression : Bool
  /// Bare words are architecture or OS names.
  names : Bool
}

///|
let text : Context = { shell: false, expression: false, names: false, }

///|
/// Tokenize `line` from `from`, reading words as `context` says.
fn inline(
  line : StringView,
  from : Int32,
  context : Context,
  sink : @syntax.TokenSink,
) -> Unit {
  // Inside the parenthesized arguments of a directive like `%attr(...)`.
  let mut arguments = false
  // In a script, the shell quote (`"` or `'`) open at this point, or 0:
  // `#` starts no comment inside quotes, and `$` expands nothing inside
  // single quotes. Macros expand everywhere, before the shell runs.
  let mut quote : UInt16 = 0
  fn toggle(c : UInt16) {
    if context.shell && c is ('"' | '\'') {
      if quote == 0 {
        quote = c
      } else if quote == c {
        quote = 0
      }
    }
  }

  for at = from, view = line[from:] {
    lexmatch view {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^%%", after=rest) => {
        sink.push(at, at + 2, escape)
        continue at + 2, rest
      }
      (re"^%", after=rest) =>
        match macro_end(line, at) {
          Some(end) => {
            let name = line[at + 1:end]
            if is_directive(name) {
              sink.push(at, end, keyword)
              arguments = end < line.length() && line[end] == '('
            } else {
              sink.push(at, end, variable)
            }
            continue end, line[end:]
          }
          None => continue at + 1, rest
        }
      (re"^\$(?:[{][A-Za-z0-9_]+[}]|[A-Za-z_][A-Za-z0-9_]*)" as s, after=rest) => {
        let end = at + s.length()
        if context.shell && quote != '\'' {
          sink.push(at, end, variable)
        }
        continue end, rest
      }
      (re"^#", after=rest) => {
        // A shell comment starts a word outside quotes.
        if context.shell &&
          quote == 0 &&
          (
            at == 0 ||
            line[at - 1]
            is (' ' | '\t' | ';' | '&' | '|' | '(' | ')' | '<' | '>')
          ) {
          sink.push(at, line.length(), comment)
          break
        }
        continue at + 1, rest
      }
      (re"^[(),]", after=rest) => {
        if arguments || context.expression {
          sink.push(at, at + 1, punctuation)
        }
        if line[at] == ')' {
          arguments = false
        }
        continue at + 1, rest
      }
      (re"^\"[^\"]*\"?" as s, after=rest) =>
        if context.expression {
          let end = at + s.length()
          quoted(line, at, end, sink)
          continue end, rest
        } else {
          if at == 0 || line[at - 1] != '\\' {
            toggle(line[at])
          }
          continue at + 1, view[1:]
        }
      (re"^(?:&&|\|\||[<>!=]=?)" as s, after=rest) => {
        let end = at + s.length()
        if context.expression {
          sink.push(at, end, operator)
        }
        continue end, rest
      }
      _ => {
        let end = word_end(line, at)
        let word = line[at:end]
        let tag = if is_number(word) && (arguments || context.expression) {
          Some(number)
        } else if context.names && word is ['A'..<='Z' | 'a'..<='z' | '_', ..] {
          Some(constant)
        } else {
          None
        }
        if tag is Some(tag) {
          sink.push(at, end, tag)
        }
        for i in at..<end {
          if i == at || line[i - 1] != '\\' {
            toggle(line[i])
          }
        }
        continue end, line[end:]
      }
    }
  }
}

///|
/// A quoted string in an expression from `start` to `end`, with the macros
/// in it, which expand before the expression is read.
fn quoted(
  line : StringView,
  start : Int32,
  end : Int32,
  sink : @syntax.TokenSink,
) -> Unit {
  let mut from = start
  let mut at = start + 1
  while at < end {
    if line[at] == '%' && macro_end(line, at) is Some(stop) {
      let stop = if stop < end { stop } else { end }
      sink.push(from, at, string)
      sink.push(at, stop, variable)
      from = stop
      at = stop
    } else {
      at += 1
    }
  }
  sink.push(from, end, string)
}

///|
fn is_number(word : StringView) -> Bool {
  lexmatch word {
    re"^[0-9]+(?:\.[0-9]+)*$" => true
    _ => false
  }
}

///|
/// The end of the plain word at `from`: up to a space, a macro, a shell
/// variable or a character `inline` reads on its own.
fn word_end(line : StringView, from : Int32) -> Int32 {
  let mut end = from
  while end < line.length() {
    match line[end] {
      ' '
      | '\t'
      | '%'
      | '$'
      | '('
      | ')'
      | ','
      | '"'
      | '<'
      | '>'
      | '='
      | '!'
      | '&'
      | '|' => break
      _ => end += 1
    }
  }
  if end == from {
    from + 1
  } else {
    end
  }
}

///|
/// A `%changelog` line: `* date name <email> - version` heads an entry,
/// and `-` starts an item.
fn changelog(line : StringView, sink : @syntax.TokenSink) -> Unit {
  lexmatch line {
    (re"^[*][ \t]*", after=rest) => {
      sink.push(0, 1, punctuation)
      references(line, line.length() - rest.length(), Some(heading), sink)
    }
    (re"^[ \t]*-[ \t]", after=rest) => {
      let dash = line.length() - rest.length() - 2
      sink.push(dash, dash + 1, punctuation)
      references(line, dash + 1, None, sink)
    }
    _ => references(line, 0, None, sink)
  }
}

///|
/// Text from `from` with e-mail addresses and bug references as links and
/// the rest as `base`.
fn references(
  line : StringView,
  from : Int32,
  base : @syntax.Tag?,
  sink : @syntax.TokenSink,
) -> Unit {
  for at = from, view = line[from:] {
    lexmatch view {
      re"^$" => break
      (
        re"^[A-Za-z0-9_.%+\-]+@[A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)+" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), link)
        continue at + s.length(), rest
      }
      (
        re"^https?://[^ \t<>()\[\]{}\"']*[^ \t<>()\[\]{}\"'.,;:!?]" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), link)
        continue at + s.length(), rest
      }
      (
        re"^(?:(?:bsc|boo|bnc|bmo|bko|rh|rhbz|lp|fate|jsc|gh)#[A-Za-z0-9_/\-]*[0-9]+|CVE-[0-9][0-9][0-9][0-9]-[0-9]+)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), link)
        continue at + s.length(), rest
      }
      (re"^[A-Za-z0-9_.%+\-]+|^." as s, after=rest) => {
        if base is Some(tag) {
          sink.push(at, at + s.length(), tag)
        }
        continue at + s.length(), rest
      }
    }
  }
}

///|
/// The end of the whitespace at `from`.
fn spaces_end(line : StringView, from : Int32) -> Int32 {
  let mut at = from
  while at < line.length() && line[at] is (' ' | '\t') {
    at += 1
  }
  at
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let indent = spaces_end(line, 0)
  // Comments are whole lines, except in free text, and in scripts where
  // the shell reads them.
  if indent < line.length() &&
    line[indent] == '#' &&
    !(state is (Description | Changelog)) {
    sink.push(indent, line.length(), comment)
    return state
  }
  lexmatch line[indent:] {
    (re"^%[A-Za-z_][A-Za-z0-9_]*" as s, after=_) => {
      let name = s[1:]
      let end = indent + s.length()
      // Sections start in the first column; `%prepare` is not `%prep`.
      if indent == 0 && section(name) is Some(next) {
        sink.push(0, end, heading)
        inline(line, end, text, sink)
        return next
      }
      match conditional(name) {
        Some(kind) => {
          sink.push(indent, end, keyword)
          let context = match kind {
            Expression => { shell: false, expression: true, names: false, }
            Names => { shell: false, expression: false, names: true, }
            Bare => text
          }
          inline(line, end, context, sink)
          return state
        }
        None => ()
      }
      if name is ("define" | "global" | "undefine") {
        sink.push(indent, end, keyword)
        let start = spaces_end(line, end)
        lexmatch line[start:] {
          (re"^[A-Za-z_][A-Za-z0-9_]*" as defined, after=_) => {
            let after = start + defined.length()
            sink.push(start, after, declaration)
            inline(line, after, text, sink)
          }
          _ => inline(line, start, text, sink)
        }
        return state
      }
    }
    _ => ()
  }
  match state {
    Preamble =>
      lexmatch line {
        (re"^[A-Za-z][A-Za-z0-9]*(?:\([^)]*\))?" as tag, after=rest) => {
          guard rest is [':', ..] else {
            inline(line, 0, text, sink)
            return state
          }
          let colon = tag.length()
          sink.push(0, colon, property)
          sink.push(colon, colon + 1, punctuation)
          let name_end = match tag.find("(") {
            Some(i) => i
            None => colon
          }
          let name = tag[:name_end]
          let context = if is_architecture_tag(name) {
            { shell: false, expression: false, names: true, }
          } else if is_expression_tag(name) {
            { shell: false, expression: true, names: false, }
          } else {
            text
          }
          inline(line, colon + 1, context, sink)
        }
        _ => inline(line, 0, text, sink)
      }
    Script =>
      inline(line, 0, { shell: true, expression: false, names: false, }, sink)
    Changelog => changelog(line, sink)
    Description | Files => inline(line, 0, text, sink)
  }
  state
}
