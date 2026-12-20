///|
/// What MoonBit folds: brackets, runs of plain `//` comments (it has only
/// line comments; `///` doc comments document what follows them), and its
/// outline: top-level declarations fold their bodies and keep their headers
/// visible (`outline`).
let folding : ReadOnlyArray[@syntax.FoldRule] = [
  Brackets("{}[]()"),
  LineComments("//", docs=Some("///")),
  Outline(outline),
]

///|
/// MoonBit as a `Mode[State]`. No MoonBit token survives a line end
/// (strings, `#|` and `$|` all stop there), so without `resolve` every line
/// starts in plain code and the state never changes.
///
/// Within a line the lexer is openseek's `lexmatch` lexer, plus the
/// context CodeMirror's MoonBit mode colors: the name after `fn`, `let`,
/// `const` and the type keywords is a declaration, a `Type::` qualifier
/// before a method name is a type, built-in types differ from user types,
/// `x~` and `y?` are labelled arguments, `@pkg` and `#attribute` are meta.
///
/// With `resolve`, a `// language = <name>` comment marks the next `#|`
/// block as text in that language: each line's `#|` stays a string marker
/// and the text after it is highlighted by the language `resolve` names,
/// whose state is carried from one `#|` line to the next. The comment may
/// stand before the block or before the `let` that holds it, and the block
/// may start after code (`let doc = #|...`). A blank line cancels a waiting
/// comment, and the block ends at its first line without `#|`. The
/// mode then reads one line ahead, for embedded languages such as Markdown
/// whose underlined headings need it. Without `resolve`, `#|` blocks are
/// plain strings.
///
/// It indents as `moon fmt` lays code out, by brackets, continuations
/// and `#|` blocks (`rules.mbt`).
pub fn mode(resolve? : (String) -> @syntax.Tokenizer?) -> @syntax.Mode[State] {
  match resolve {
    None =>
      @syntax.Mode::new("moonbit", initial=plain, tokenize_line=(
        line,
        state,
        sink,
      ) => {
        ignore(lex_line(line, sink))
        state
      })
      .with_indent_rules(rules())
      .with_folding(folding)
    Some(resolve) => {
      let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
      @syntax.Mode::new("moonbit", initial=plain, lookahead=1, tokenize_line=(
        line,
        state,
        sink,
      ) => languages.tokenize_line(line, state, sink))
      .with_indent_rules(rules())
      .with_folding(folding)
    }
  }
}

///|
/// The state between two lines: whether a `// language = <name>` comment
/// is waiting for its `#|` block, or such a block is open.
#derive(Eq, Hash, Debug)
struct State {
  inject : Inject
}

///|
#derive(Eq, Hash, Debug)
priv enum Inject {
  Off
  /// A directive named this language; its `#|` block has not started.
  Pending(Int32)
  /// Inside a `#|` block in this language, in this state.
  Active(Int32, @syntax.TokenizerState)
}

///|
let plain : State = { inject: Off, }

///|
/// Languages named by directives so far, memoized so that a state only
/// stores a small index.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
/// Names that resolve to nothing are not remembered: a half-typed name
/// would otherwise stay in the table for good.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  guard (self.resolve)(name) is Some(tokenizer) else { return -1 }
  self.tokenizers.push(tokenizer)
  let index = self.tokenizers.length() - 1
  self.names[name] = index
  index
}

///|
/// The offset just past a leading `#|`, after indentation, or `None` when
/// the line does not start a raw string line.
fn raw_prefix(line : StringView) -> Int32? {
  let (_, start) = @syntax.leading_whitespace(line)
  if start + 1 < line.length() && line[start] == '#' && line[start + 1] == '|' {
    Some(start + 2)
  } else {
    None
  }
}

///|
/// The language a `// language = <name>` comment names, lowercased, or
/// `None` for any other comment. `:` may stand for `=`.
fn directive(comment : StringView) -> String? {
  guard comment is ['/', '/', .. rest] else { return None }
  let rest = rest.trim_start()
  guard rest.has_prefix("language") else { return None }
  let rest = rest["language".length():].trim_start()
  guard rest is ['=' | ':', .. rest] else { return None }
  let name = rest.trim()
  guard name.length() > 0 else { return None }
  for c in name.code_units() {
    if c is (' ' | '\t') {
      return None
    }
  }
  Some(name.to_lower().to_owned())
}

///|
fn Languages::tokenize_line(
  self : Languages,
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let open = match state.inject {
    Pending(lang) => Some((lang, self.tokenizers[lang].initial))
    Active(lang, inner) => Some((lang, inner))
    Off => None
  }
  // A line that starts with `#|` opens or continues the block.
  if raw_prefix(line) is Some(content) && open is Some((lang, inner)) {
    return {
      inject: Active(lang, self.embed(line, content, lang, inner, sink)),
    }
  }
  // Otherwise the line is MoonBit. A waiting directive's block may still
  // open on it, after code, as in `let doc = #|...`.
  let (named, raw) = lex_line(
    line,
    sink,
    stop_at_raw=state.inject is Pending(_),
  )
  if raw is Some(at) && state.inject is Pending(lang) {
    let inner = self.tokenizers[lang].initial
    return {
      inject: Active(lang, self.embed(line, at + 2, lang, inner, sink)),
    }
  }
  match named {
    Some(name) => {
      let lang = self.index(name)
      { inject: if lang >= 0 { Pending(lang) } else { Off }, }
    }
    None =>
      match state.inject {
        // A blank line cancels a directive; code before the block keeps it.
        Pending(_) if line.trim().length() == 0 => plain
        Pending(_) => state
        // The block ended at this line, which has no `#|`.
        Active(_, _) => plain
        Off => state
      }
  }
}

///|
/// Mark the `#|` before `content` as a string and run language `lang` over
/// the rest of the line. It reads ahead through the following `#|` lines,
/// without their prefix, and no further than the block.
fn Languages::embed(
  self : Languages,
  line : StringView,
  content : Int32,
  lang : Int32,
  inner : @syntax.TokenizerState,
  sink : @syntax.TokenSink,
) -> @syntax.TokenizerState {
  sink.push(content - 2, content, string)
  sink.embed(content, self.tokenizers[lang], line[content:], inner, following=following => {
    raw_prefix(following).map(at => following[at:])
  })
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
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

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
/// Lexical modes within one line, top first.
priv enum Lex {
  Code
  Text(@syntax.Tag)
  MultilineText
  Interpolation
  InterpolationBrace
}

///|
/// What the next identifier means, from the keyword before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `fn`: an optional `[generics]`, `Type::`, then the name.
  FunctionName
  /// Inside `fn[...]`, at this bracket depth.
  Generics(Int32)
  /// After `let` (and `let mut`).
  BindingName
  /// After `const`.
  ConstantName
  /// After `struct`, `enum`, `trait`, `type` and the like.
  TypeName
}

///|
/// The keyword table, or `None` for an ordinary identifier.
fn keyword_expect(word : StringView) -> Expect? {
  keyword_expects.get(word)
}

///|
let keyword_expects : @syntax.WordMap[Expect] = @syntax.WordMap::new([
  (["fn"], FunctionName),
  (["let", "letrec"], BindingName),
  (["const"], ConstantName),
  (
    ["struct", "enum", "enumview", "extenum", "trait", "type", "suberror"],
    TypeName,
  ),
  (
    [
      "and", "as", "async", "break", "catch", "continue", "declare", "defer", "derive",
      "else", "errdefer", "extend", "extern", "for", "guard", "if", "impl", "import",
      "in", "is", "lexmatch", "lexscan", "loop", "match", "mut", "nobreak", "nocancel",
      "noraise", "package", "priv", "proof_assert", "proof_let", "pub", "raise",
      "readonly", "return", "test", "throw", "try", "using", "var", "where", "while",
      "with", "true", "false", "_",
    ],
    Nothing,
  ),
])

///|
/// Names the language provides.
fn builtin(word : StringView) -> @syntax.Tag? {
  builtins.get(word)
}

///|
let builtins : @syntax.WordMap[@syntax.Tag] = @syntax.WordMap::new([
  (
    [
      "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
      "UInt64", "Byte", "Bool", "Char", "Double", "Float", "String", "StringView",
      "Bytes", "BytesView", "Unit", "Array", "ArrayView", "FixedArray", "ReadOnlyArray",
      "Map", "Set", "Option", "Result", "Ref", "Iter", "Iter2", "Json", "BigInt",
      "Error", "Self", "Some", "None", "Ok", "Err",
    ],
    builtin_type,
  ),
  (["self"], builtin_variable),
])

///|
fn is_capitalized(word : StringView) -> Bool {
  word[0] is ('A'..<='Z')
}

///|
/// Whether a call follows: `f(`, `f!(` or `f?(`, with spaces allowed.
fn is_call(after : StringView) -> Bool {
  lexmatch after {
    (
      re"^[ \t\v\f\u{a0}\u{feff}\u{1680}\u{2000}-\u{200a}\u{202f}\u{205f}\u{3000}]*[!?]?[ \t\v\f\u{a0}\u{feff}\u{1680}\u{2000}-\u{200a}\u{202f}\u{205f}\u{3000}]*\(",
      after=_,
    ) => true
    _ => false
  }
}

///|
/// A labelled argument's sigil: `x~`, or `y?` not followed by `=`, `?` or
/// a call.
fn label_sigil(after : StringView) -> Bool {
  match after {
    ['~', '=' | '?', ..] => false
    ['~', ..] => true
    ['?', '=' | '?' | '(', ..] => false
    ['?', ..] => true
    _ => false
  }
}

///|
/// The tag of an identifier that no keyword governs.
fn reference(
  word : StringView,
  rest : StringView,
  after_dot : Bool,
) -> @syntax.Tag {
  if is_capitalized(word) {
    return builtin(word).unwrap_or(type_)
  }
  if is_call(rest) {
    return function
  }
  if after_dot {
    return property
  }
  builtin(word).unwrap_or(variable)
}

///|
/// Lex one line of MoonBit into `sink`. Returns the language named by a
/// `// language = <name>` comment on the line, if any, and with
/// `stop_at_raw`, the offset of a `#|` in code, where lexing stopped.
fn lex_line(
  line : StringView,
  sink : @syntax.TokenSink,
  stop_at_raw~ : Bool = false,
) -> (String?, Int32?) {
  let mut named : String? = None
  let mut raw : Int32? = None
  let mut expect : Expect = Nothing
  // Any token other than the ones that extend a definition ends it.
  fn settle() {
    if !(expect is Generics(_)) {
      expect = Nothing
    }
  }

  for at = 0, view = line, modes = @list.singleton(Code) {
    match modes {
      More(Text(tag), tail~) =>
        lexmatch view with longest {
          re"^$" => break
          (
            re"^\\(?:u[{][0-9a-fA-F]+[}]|u[0-9a-fA-F]{4}|x[0-9a-fA-F]{2}|o[0-3][0-7]{2})" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, modes
          }
          (re"^\\[{]", after=rest) => {
            sink.push(at, at + 2, escape)
            continue at + 2, rest, modes.prepend(Interpolation)
          }
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, modes
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, tag)
            continue at + 1, rest, tail
          }
          (re"^[^\"\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, tag)
            continue end, rest, modes
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, tag)
            continue end, rest, modes
          }
        }
      More(MultilineText, tail=_) =>
        lexmatch view with longest {
          re"^$" => break
          (re"^\\[{]", after=rest) => {
            sink.push(at, at + 2, escape)
            continue at + 2, rest, modes.prepend(Interpolation)
          }
          (
            re"^\\(?:u[{][0-9a-fA-F]+[}]|u[0-9a-fA-F]{4}|x[0-9a-fA-F]{2}|o[0-3][0-7]{2}|.)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, modes
          }
          (re"^[^\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, modes
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, string)
            continue end, rest, modes
          }
        }
      More(top, tail~) =>
        lexmatch view with longest {
          re"^$" => break
          (
            re"^[ \t\v\f\u{a0}\u{feff}\u{1680}\u{2000}-\u{200a}\u{202f}\u{205f}\u{3000}]+" as s,
            after=rest,
          ) => continue at + s.length(), rest, modes
          (re"^///.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, doc_comment)
            continue end, rest, modes
          }
          (re"^//.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            if directive(s) is Some(name) {
              named = Some(name)
            }
            continue end, rest, modes
          }
          (re"^#\|.*" as s, after=rest) => {
            if stop_at_raw {
              raw = Some(at)
              break
            }
            let end = at + s.length()
            sink.push(at, end, string)
            settle()
            continue end, rest, modes
          }
          (re"^\$\|", after=rest) => {
            sink.push(at, at + 2, string)
            settle()
            continue at + 2, rest, modes.prepend(MultilineText)
          }
          (
            re"^#[a-zA-Z_][a-zA-Z0-9_]*(?:\.[a-zA-Z_][a-zA-Z0-9_]*)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, meta)
            settle()
            continue end, rest, modes
          }
          (re"^(?:b|re)?\"" as s, after=rest) => {
            let end = at + s.length()
            let tag = if s == "re\"" { regexp } else { string }
            sink.push(at, end, tag)
            settle()
            continue end, rest, modes.prepend(Text(tag))
          }
          (re"^b?'(?:\\.|[^'\\])+'" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            settle()
            continue end, rest, modes
          }
          // An exponent needs a `.`, as in the compiler: `1e3` is `1`, `e3`.
          (
            re"^(?:0[xX][0-9a-fA-F][0-9a-fA-F_]*|0[oO][0-7][0-7_]*|0[bB][01][01_]*|[0-9][0-9_]*)(?:UL|[ULNF])?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            settle()
            continue end, rest, modes
          }
          (
            re"^(?:[0-9][0-9_]*\.[0-9_]*(?:[eE][+\-]?[0-9][0-9_]*)?F?|0[xX][0-9a-fA-F][0-9a-fA-F_]*\.[0-9a-fA-F_]*(?:[pP][+\-]?[0-9][0-9_]*F?)?)" as s,
            after=rest,
          ) => {
            settle()
            // The compiler backs off before `..`: `1..=3` is not `1.`.
            if s.has_suffix(".") && rest.has_prefix(".") {
              let size = s.length() - 1
              sink.push(at, at + size, number)
              continue at + size, view[size:], modes
            }
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, modes
          }
          (
            re"^@[a-zA-Z_][a-zA-Z0-9_\-]*(?:/[a-zA-Z_][a-zA-Z0-9_\-]*)*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, meta)
            settle()
            continue end, rest, modes
          }
          (re"^\.[0-9]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, at + 1, punctuation)
            sink.push(at + 1, end, number)
            settle()
            continue end, rest, modes
          }
          (
            re"^[a-zA-Z_\u{a1}-\u{ac}\u{ae}-\u{2af}\u{1100}-\u{11ff}\u{1e00}-\u{1eff}\u{2070}-\u{209f}\u{2150}-\u{218f}\u{2e80}-\u{2eff}\u{2ff0}-\u{2fff}\u{3001}-\u{30ff}\u{31c0}-\u{9fff}\u{ac00}-\u{d7ff}\u{f900}-\u{faff}\u{fe00}-\u{fe0f}\u{fe30}-\u{fe4f}\u{1f000}-\u{1fbff}\u{20000}-\u{2a6df}\u{2a700}-\u{2ebef}\u{2f800}-\u{2fa1f}\u{30000}-\u{323af}\u{e0100}-\u{e01ef}][a-zA-Z0-9_\u{a1}-\u{ac}\u{ae}-\u{2af}\u{1100}-\u{11ff}\u{1e00}-\u{1eff}\u{2070}-\u{209f}\u{2150}-\u{218f}\u{2e80}-\u{2eff}\u{2ff0}-\u{2fff}\u{3001}-\u{30ff}\u{31c0}-\u{9fff}\u{ac00}-\u{d7ff}\u{f900}-\u{faff}\u{fe00}-\u{fe0f}\u{fe30}-\u{fe4f}\u{1f000}-\u{1fbff}\u{20000}-\u{2a6df}\u{2a700}-\u{2ebef}\u{2f800}-\u{2fa1f}\u{30000}-\u{323af}\u{e0100}-\u{e01ef}]*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            // Dot identifiers bypass the keyword table in the compiler lexer.
            let after_dot = at > 0 &&
              line[at - 1] == '.' &&
              (at < 2 || line[at - 2] != '.')
            if !after_dot && keyword_expect(s) is Some(next) {
              if s == "extend" && is_call(rest) {
                sink.push(at, end, function)
                settle()
              } else if s == "mut" && expect == BindingName {
                sink.push(at, end, keyword)
              } else {
                sink.push(at, end, keyword)
                if !(expect is Generics(_)) {
                  expect = next
                }
              }
              continue end, rest, modes
            }
            match expect {
              FunctionName if is_capitalized(s) && rest is [':', ':', ..] => {
                // `fn Type::name`: the qualifier, then the name.
                sink.push(at, end, builtin(s).unwrap_or(type_))
                continue end, rest, modes
              }
              FunctionName => {
                sink.push(at, end, function.add(Declaration))
                expect = Nothing
                continue end, rest, modes
              }
              BindingName => {
                sink.push(at, end, variable.add(Declaration))
                expect = Nothing
                continue end, rest, modes
              }
              ConstantName => {
                sink.push(at, end, variable.add(Declaration).add(Readonly))
                expect = Nothing
                continue end, rest, modes
              }
              TypeName if is_capitalized(s) => {
                sink.push(at, end, type_.add(Declaration))
                expect = Nothing
                continue end, rest, modes
              }
              _ => ()
            }
            settle()
            // Labels are lowercase: `Int?` is an option type.
            if !after_dot && !is_capitalized(s) && label_sigil(rest) {
              sink.push(at, end + 1, attribute)
              continue end + 1, rest[1:], modes
            }
            sink.push(at, end, reference(s, rest, after_dot))
            continue end, rest, modes
          }
          (re"^(?:\.\.(?:\.|<=?|=)?|>=?\.\.|[∀∃→])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            settle()
            continue end, rest, modes
          }
          (re"^[+\-*/%=<>!&^~?\|]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            settle()
            continue end, rest, modes
          }
          (re"^[\[]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = match expect {
              FunctionName => Generics(1)
              Generics(n) => Generics(n + 1)
              _ => Nothing
            }
            continue at + 1, rest, modes
          }
          (re"^[\]]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = match expect {
              Generics(1) => FunctionName
              Generics(n) => Generics(n - 1)
              _ => Nothing
            }
            continue at + 1, rest, modes
          }
          (re"^:", after=rest) => {
            sink.push(at, at + 1, punctuation)
            // `fn Type::name` keeps waiting for the name.
            if expect != FunctionName {
              settle()
            }
            continue at + 1, rest, modes
          }
          (re"^[(),;.]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            settle()
            continue at + 1, rest, modes
          }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            settle()
            if top is (Interpolation | InterpolationBrace) {
              continue at + 1, rest, modes.prepend(InterpolationBrace)
            }
            continue at + 1, rest, modes
          }
          (re"^[}]", after=rest) => {
            settle()
            if top is Interpolation {
              sink.push(at, at + 1, escape)
              continue at + 1, rest, tail
            }
            sink.push(at, at + 1, punctuation)
            if top is InterpolationBrace {
              continue at + 1, rest, tail
            }
            continue at + 1, rest, modes
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            settle()
            continue end, rest, modes
          }
        }
      Empty => break
    }
  }
  (named, raw)
}
