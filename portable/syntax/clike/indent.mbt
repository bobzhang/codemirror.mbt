// CodeMirror 5's C-like indentation (clike.js, and dart.js for Dart),
// ported line for line.
//
// Upstream keeps a stack of contexts in its tokenizer state: `}`, `)` and
// `]` for open brackets, `statement` for a statement that has not ended,
// and `top` at the bottom. Its `indent` reads that stack. The native lexer
// keeps no such stack, so the indenter rebuilds it: each line is cut into
// CodeMirror's tokens (comment and string ranges come from the native
// tokens, code is cut by upstream's own rules) and every token updates the
// stack as upstream's `token` does. The per-dialect hooks that change the
// stack or the answer are reproduced too.

///|
/// What a statement remembers of the token that opened it: upstream
/// compares a statement's `info` (that token's text) with these.
#derive(Eq, Hash)
priv enum Opener {
  Ordinary
  /// `switch`: the block after it indents its `case` bodies.
  Switch
  /// `namespace`: the block after it is still the top scope.
  Namespace
  /// `template`, which C++ does not indent after.
  Template
  /// A word starting with `@`, which Objective-C does not indent after.
  AtWord
}

///|
/// One of upstream's context types.
#derive(Eq, Hash)
priv enum Context {
  Top
  /// `{`, closed by `}`.
  Block
  /// `(`, closed by `)`.
  Parens
  /// `[`, closed by `]`.
  Squares
  Statement(Opener)
}

///|
/// Upstream's `prevToken`: the style of the last token that was not a
/// comment or meta, or its punctuation when it had no style.
#derive(Eq, Hash)
priv enum Style {
  Unset
  Variable
  Type
  Def
  Operator
  Punct(UInt16)
  /// Any other style: keyword, string, number, atom, built-in.
  OtherStyle
}

///|
/// The indentation state after a line: upstream's contexts (`indented` is
/// a frame's `base`, `align` its `aligned`) and the parts of its state that
/// `indent` reads.
#derive(Eq, Hash)
priv struct Contexts {
  frames : @syntax.Frames[Context]
  /// Upstream's `state.indented`: the last line's indentation, or the
  /// indentation a closed bracket restored.
  indented : Int32
  prev : Style
  /// Upstream's `typeAtEndOfLine`: a top-level line ended in what may be a
  /// type, so the next line may continue a declaration and is left alone.
  type_line : Bool
  /// A preprocessor directive continues on the next line.
  directive : Bool
}

///|
/// What `@` starts, per dialect.
priv enum AtHook {
  /// No hook: `@` joins the name after it (Objective-C's `@interface`).
  NoAtHook
  /// Java: an annotation, except `@interface`.
  JavaAt
  /// An annotation (C#, Scala, Kotlin, Ceylon).
  AnnotationAt
  /// Dart: an annotation, dots included.
  DartAt
}

///|
/// The number syntax, per dialect.
priv enum Numbers {
  PlainNumbers
  /// `_` separates digits (Java).
  Underscored
  KotlinNumbers
  DartNumbers
  /// C++: a number runs over letters, digits, `.` and `'`.
  CppNumbers
  /// Ceylon: `#ff`, `$1010` and magnitude suffixes.
  CeylonNumbers
}

///|
priv enum Operators {
  UsualOperators
  ScalaOperators
  CeylonOperators
}

///|
/// A dialect's settings, as upstream's `parserConfig` gives them.
priv struct Rules {
  words : Words
  /// `indentStatements`: an unfinished statement indents its next line.
  statements : Bool
  /// `typeFirstDefinitions`.
  type_first : Bool
  /// `#` directives at the start of a line (`cppHook`).
  preprocessor : Bool
  /// `*` after a type is a type (`pointerHook`).
  pointers : Bool
  /// `::` joins names (C++).
  namespaces : Bool
  /// `~` is part of a name (C++).
  tilde : Bool
  at : AtHook
  /// Kotlin's `*` hook and its `indent` hook.
  kotlin : Bool
  /// Scala: `=>` in an aligned block unaligns it.
  scala_arrow : Bool
  /// Ceylon: a name after `.` is a member, definitions are not styled, and
  /// a backtick is punctuation.
  ceylon : Bool
  /// `dontIndentStatements`: `template` (C++) and `@...` (Objective-C).
  skip_template : Bool
  skip_at : Bool
  numbers : Numbers
  operators : Operators
  /// `indentSwitch`: `case` and `default:` labels are electric.
  switch_labels : Bool
}

///|
fn rules(dialect : Dialect) -> Rules {
  let base : Rules = {
    words: cm_words(dialect),
    statements: true,
    type_first: false,
    preprocessor: false,
    pointers: false,
    namespaces: false,
    tilde: false,
    at: NoAtHook,
    kotlin: false,
    scala_arrow: false,
    ceylon: false,
    skip_template: false,
    skip_at: false,
    numbers: PlainNumbers,
    operators: UsualOperators,
    switch_labels: true,
  }
  match dialect {
    C => { ..base, type_first: true, preprocessor: true, pointers: true, }
    Cpp =>
      {
        ..base,
        type_first: true,
        preprocessor: true,
        pointers: true,
        namespaces: true,
        tilde: true,
        skip_template: true,
        numbers: CppNumbers,
      }
    Java => { ..base, type_first: true, at: JavaAt, numbers: Underscored, }
    CSharp => { ..base, type_first: true, at: AnnotationAt, }
    Kotlin =>
      {
        ..base,
        statements: false,
        at: AnnotationAt,
        kotlin: true,
        numbers: KotlinNumbers,
        switch_labels: false,
      }
    Scala =>
      {
        ..base,
        statements: false,
        at: AnnotationAt,
        scala_arrow: true,
        operators: ScalaOperators,
        switch_labels: false,
      }
    ObjectiveC =>
      {
        ..base,
        type_first: true,
        preprocessor: true,
        pointers: true,
        skip_at: true,
      }
    ObjectiveCpp =>
      {
        ..base,
        type_first: true,
        preprocessor: true,
        pointers: true,
        namespaces: true,
        skip_template: true,
        skip_at: true,
        numbers: CppNumbers,
      }
    Dart => { ..base, at: DartAt, numbers: DartNumbers, }
    Glsl => { ..base, preprocessor: true, switch_labels: false, }
    NesC => { ..base, preprocessor: true, }
    Squirrel => { ..base, type_first: true, preprocessor: true, }
    Ceylon =>
      {
        ..base,
        type_first: true,
        at: AnnotationAt,
        ceylon: true,
        numbers: CeylonNumbers,
        operators: CeylonOperators,
        switch_labels: false,
      }
  }
}

///|
fn indenter(dialect : Dialect) -> @syntax.Indenter[State, Contexts] {
  let rules = rules(dialect)
  let electric = if rules.switch_labels {
    @syntax.Electric::new(words=["default:", "{", "{}", "}"], patterns=[
      (case_label_source, case_label),
    ])
  } else {
    @syntax.Electric::new(words=["{", "}"])
  }
  @syntax.Indenter::new(
    initial=config => {
      let top = @syntax.Frame::new(
        Top,
        base=config.base - config.unit,
        column=0,
        aligned=false,
      )
      {
        frames: @syntax.Frames::empty().push(top),
        indented: 0,
        prev: Unset,
        type_line: false,
        directive: false,
      }
    },
    advance=(contexts, _, facts, _, _) => rules.advance(contexts, facts),
    suggest=(contexts, lexical, target, config) => {
      rules.suggest(contexts, lexical, target, config)
    },
    electric~,
  )
}

///|
/// Upstream's electric `case` label, `/^\s*case .*?:$/`, as a JavaScript
/// regular expression source.
let case_label_source : String = "^\\s*case .*?:$"

///|
/// The portable test of `case_label_source`.
fn case_label(before : StringView) -> Bool {
  let mut i = 0
  while i < before.length() && is_space(before[i]) {
    i += 1
  }
  let rest = before[i:]
  let n = rest.length()
  guard n >= 6 && starts(rest, 0, "case ") && rest[n - 1] == ':' else {
    return false
  }
  for k in 5..<(n - 1) {
    if is_line_break(rest[k]) {
      return false
    }
  }
  true
}

///|
/// JavaScript's `\s`.
fn is_space(c : UInt16) -> Bool {
  c is ('\t' | '\n' | '\u{0B}' | '\u{0C}' | '\r' | ' ' | '\u{A0}' | '\u{1680}') ||
  c is ('\u{2000}'..<='\u{200A}') ||
  c
  is ('\u{2028}'
  | '\u{2029}'
  | '\u{202F}'
  | '\u{205F}'
  | '\u{3000}'
  | '\u{FEFF}')
}

///|
/// What JavaScript's `.` does not match.
fn is_line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | '\u{2028}' | '\u{2029}')
}

///|
/// Whether `ctx` is the bracket that `c` closes.
fn closes(c : UInt16?, ctx : Context) -> Bool {
  match (c, ctx) {
    (Some('}'), Block) | (Some(')'), Parens) | (Some(']'), Squares) => true
    _ => false
  }
}

///|
/// Upstream's `isTopScope`: no block encloses the stack but a namespace's.
fn is_top_scope(frames : @syntax.Frames[Context]) -> Bool {
  let mut at = frames
  while at.top() is Some(frame) {
    match frame.kind {
      Top => return true
      Block => {
        let below = at.pop()
        guard below.top() is Some({ kind: Statement(Namespace), .. }) else {
          return false
        }
        at = below
      }
      _ => at = at.pop()
    }
  }
  true
}

///|
fn Rules::skips(self : Rules, opener : Opener) -> Bool {
  match opener {
    Template => self.skip_template
    AtWord => self.skip_at
    _ => false
  }
}

///|
/// Upstream's `indent`.
fn Rules::suggest(
  self : Rules,
  cx : Contexts,
  lexical : State,
  target : @syntax.Target,
  config : @syntax.IndentConfig,
) -> @syntax.Indent {
  // Inside a comment, a string or a continued directive.
  if !(lexical is Code) || cx.directive {
    return Pass
  }
  if cx.type_line && is_top_scope(cx.frames) {
    return Pass
  }
  guard cx.frames.top() is Some(top) else { return Default }
  let after = target.after
  let first = after.get(0)
  let unit = config.unit
  let closing = closes(first, top.kind)
  let mut at = cx.frames
  if top.kind is Statement(_) && first == Some('}') {
    at = at.pop()
  }
  while at.top() is Some({ kind: Statement(opener), .. }) && self.skips(opener) {
    at = at.pop()
  }
  guard at.top() is Some(ctx) else { return Default }
  if self.kotlin {
    let after_closer = cx.prev is (Punct('}') | Punct(')'))
    if after_closer && after.length() == 0 {
      return Column(cx.indented)
    }
    if (cx.prev is Operator && after != "}" && !(top.kind is Block)) ||
      (cx.prev is Variable && first == Some('.')) ||
      (after_closer && first == Some('.')) {
      return Column(unit * 2 + ctx.base)
    }
    if ctx.aligned && ctx.kind is Block {
      return Column(ctx.base + (if closing { 0 } else { unit }))
    }
  }
  let switch_block = at.pop().top() is Some({ kind: Statement(Switch), .. })
  match ctx.kind {
    Statement(_) =>
      Column(ctx.base + (if first == Some('{') { 0 } else { unit }))
    _ if ctx.aligned => Column(ctx.column + (if closing { 0 } else { 1 }))
    Parens if !closing => Column(ctx.base + unit)
    _ => {
      let label = !closing && switch_block && !is_case_or_default(after)
      Column(
        ctx.base +
        (if closing { 0 } else { unit }) +
        (if label { unit } else { 0 }),
      )
    }
  }
}

///|
/// `/^(?:case|default)\b/`.
fn is_case_or_default(text : StringView) -> Bool {
  let word = if starts(text, 0, "case") {
    4
  } else if starts(text, 0, "default") {
    7
  } else {
    return false
  }
  !(text.get(word) is Some('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_'))
}

///|
/// Where a native token's range puts a position.
#derive(Eq)
priv enum Span {
  /// Code up to this offset, where the next comment or string starts.
  InCode(Int32)
  /// A comment run, from its start to its end.
  InComment(Int32, Int32)
  /// A string run, from its start to its end.
  InString(Int32, Int32)
}

///|
/// One line being cut into upstream's tokens.
priv struct Scan {
  rules : Rules
  text : StringView
  tokens : ArrayView[@syntax.Token]
  /// The first native token that may cover the position.
  mut next : Int32
  /// The first comment or string token from `next` on (`-1` before the
  /// first search).
  mut stop : Int32
  mut frames : @syntax.Frames[Context]
  /// The top frame was opened on this line and no token has followed:
  /// upstream's `align == null`.
  mut pending : Bool
  mut indented : Int32
  mut prev : Style
  mut type_line : Bool
  mut start_of_line : Bool
  indent : Int32
  tab_size : Int32
  /// The last column computed, at `column_at`: tokens come in order.
  mut column_at : Int32
  mut column : Int32
}

///|
/// Upstream's `token` over every token of a line.
fn Rules::advance(
  self : Rules,
  cx : Contexts,
  facts : @syntax.LineFacts,
) -> Contexts {
  // Upstream's `token` never sees an empty line.
  if facts.text.length() == 0 {
    return cx
  }
  let scan : Scan = {
    rules: self,
    text: facts.text,
    tokens: facts.tokens,
    next: 0,
    stop: -1,
    frames: cx.frames,
    pending: false,
    indented: facts.indent,
    prev: cx.prev,
    type_line: cx.type_line,
    start_of_line: true,
    indent: facts.indent,
    tab_size: facts.tab_size,
    column_at: 0,
    column: 0,
  }
  let directive = scan.run(cx.directive)
  if scan.frames == cx.frames &&
    scan.indented == cx.indented &&
    scan.prev == cx.prev &&
    scan.type_line == cx.type_line &&
    directive == cx.directive {
    return cx
  }
  {
    frames: scan.frames,
    indented: scan.indented,
    prev: scan.prev,
    type_line: scan.type_line,
    directive,
  }
}

///|
/// The visual column of `offset`, at or after the last one asked.
fn Scan::column_of(self : Scan, offset : Int32) -> Int32 {
  if offset < self.column_at {
    self.column_at = 0
    self.column = 0
  }
  for i in self.column_at..<offset {
    if self.text[i] == '\t' {
      self.column += self.tab_size - self.column % self.tab_size
    } else {
      self.column += 1
    }
  }
  self.column_at = offset
  self.column
}

///|
/// Which native range holds `pos`: comments and strings (with their
/// escapes and interpolation delimiters) are the native lexer's; the rest
/// is code. Positions are asked in order.
fn Scan::span(self : Scan, pos : Int32) -> Span {
  let tokens = self.tokens
  while self.next < tokens.length() && tokens[self.next].end <= pos {
    self.next += 1
  }
  // The first comment or string token from `next` on, kept between calls
  // so that a long line of code is walked once.
  if self.stop < self.next {
    self.stop = self.next
    while self.stop < tokens.length() &&
          class_of(tokens[self.stop].tag) is InCode(_) {
      self.stop += 1
    }
  }
  guard self.stop < tokens.length() else { return InCode(self.text.length()) }
  let token = tokens[self.stop]
  if token.start > pos {
    return InCode(token.start)
  }
  // Contiguous tokens of the same class are one run.
  let class = class_of(token.tag)
  let mut start = self.stop
  while start > 0 &&
        tokens[start - 1].end == tokens[start].start &&
        class_of(tokens[start - 1].tag) == class {
    start -= 1
  }
  let mut last = self.stop
  while last + 1 < tokens.length() &&
        tokens[last + 1].start == tokens[last].end &&
        class_of(tokens[last + 1].tag) == class {
    last += 1
  }
  let (from, end) = (tokens[start].start, tokens[last].end)
  match class {
    InComment(_, _) => InComment(from, end)
    _ => InString(from, end)
  }
}

///|
/// A tag's class, with placeholder offsets.
fn class_of(tag : @syntax.Tag) -> Span {
  match tag.token_type() {
    Comment => InComment(0, 0)
    String | Escape => InString(0, 0)
    _ => InCode(0)
  }
}

///|
/// Whether a token can start at `pos`: it is code, or a comment or string
/// run starts there. (Squirrel's lexer makes `#` a comment; upstream
/// reads it as a directive.)
fn Scan::fresh(self : Scan, pos : Int32) -> Bool {
  match self.span(pos) {
    InCode(_) => true
    InComment(start, _) | InString(start, _) => start == pos
  }
}

///|
/// Cuts the line into tokens; returns whether a directive continues on
/// the next line.
fn Scan::run(self : Scan, directive_before : Bool) -> Bool {
  let text = self.text
  let n = text.length()
  let mut directive = directive_before
  let mut pos = 0
  while pos < n {
    let c = text[pos]
    if is_space(c) {
      let start = pos
      while pos < n && is_space(text[pos]) {
        pos += 1
      }
      if pos == n {
        self.end_of_line(start)
      }
      continue
    }
    // `cppHook`: a directive runs to a comment or the end of the line, and
    // a final `\` continues it. It is meta, which changes nothing.
    if directive ||
      (
        c == '#' &&
        self.rules.preprocessor &&
        self.start_of_line &&
        self.fresh(pos)
      ) {
      let mut j = if directive { pos } else { pos + 1 }
      directive = false
      while j < n {
        if text[j] == '\\' && j == n - 1 {
          directive = true
          j = n
        } else if text[j] == '/' &&
          j + 1 < n &&
          (text[j + 1] == '/' || text[j + 1] == '*') {
          break
        } else {
          j += 1
        }
      }
      pos = j
      continue
    }
    match self.span(pos) {
      InComment(_, end) => pos = end
      InString(_, end) => {
        let opener : Opener = if c == '@' { AtWord } else { Ordinary }
        self.token(pos, end, OtherStyle, opener~)
        pos = end
      }
      InCode(limit) => pos = self.code(pos, limit)
    }
  }
  directive
}

///|
/// One token of code at `pos`, cut by upstream's `tokenBase` and the
/// dialect's hooks; returns where it ends. `limit` is where the next
/// comment or string starts.
fn Scan::code(self : Scan, pos : Int32, limit : Int32) -> Int32 {
  let rules = self.rules
  let text = self.text
  let c = text[pos]
  // Hooks.
  match c {
    '*' if rules.kotlin => {
      let style : Style = if self.prev is Punct('.') {
        Variable
      } else {
        Operator
      }
      self.token(pos, pos + 1, style)
      return pos + 1
    }
    '*' if rules.pointers && self.prev is Type => {
      self.token(pos, pos + 1, Type)
      return pos + 1
    }
    '@' => {
      let meta = match rules.at {
        NoAtHook => false
        JavaAt => !starts(text, pos + 1, "interface")
        AnnotationAt | DartAt => true
      }
      if meta {
        let dots = rules.at is DartAt
        let mut end = pos + 1
        while end < limit &&
              (
                is_ascii_word(text[end]) ||
                text[end] == '$' ||
                (dots && text[end] == '.')
              ) {
          end += 1
        }
        return end
      }
    }
    '=' if rules.scala_arrow &&
      pos + 1 < limit &&
      text[pos + 1] == '>' &&
      !self.pending &&
      self.frames.top() is Some({ kind: Block, aligned: true, .. } as top) => {
      self.token(pos, pos + 2, Operator)
      // The block is opened anew, unaligned unless code follows on this
      // line.
      self.frames = self.frames.pop().push(with_aligned(top, false))
      self.pending = true
      return pos + 2
    }
    // Ceylon: `'` and the name after it are an atom.
    '\'' if rules.ceylon => {
      let end = self.name_end(pos + 1, limit)
      self.token(pos, end, OtherStyle)
      return end
    }
    '0'..<='9' if rules.numbers is CppNumbers => {
      let mut end = pos + 1
      while end < limit &&
            (is_ascii_word(text[end]) || text[end] is ('.' | '\'')) {
        end += 1
      }
      self.token(pos, end, OtherStyle)
      return end
    }
    _ => ()
  }
  if self.is_number_start(c) {
    let end = self.number_end(pos, limit)
    if end > pos {
      self.token(pos, end, OtherStyle)
      return end
    }
  }
  if c is ('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.') ||
    (rules.ceylon && c == '`') {
    self.token(pos, pos + 1, Punct(c))
    return pos + 1
  }
  if self.is_operator(c) {
    let mut end = pos + 1
    while end < limit &&
          self.is_operator(text[end]) &&
          !(text[end] == '/' && text.get(end + 1) is Some('/' | '*')) {
      end += 1
    }
    self.token(pos, end, Operator)
    return end
  }
  // A name: the first character, whatever it is, and the name characters
  // after it.
  let mut end = self.name_end(pos + 1, limit)
  if rules.namespaces {
    while end + 2 <= limit && text[end] == ':' && text[end + 1] == ':' {
      end = self.name_end(end + 2, limit)
    }
  }
  let word = text[pos:end]
  let words = rules.words
  let (style, block, def) = if words.keywords.contains(word) {
    (OtherStyle, words.blocks.contains(word), words.defs.contains(word))
  } else if (words.types)(word) {
    (Type, false, false)
  } else if words.builtin.contains(word) ||
    (words.reserved && is_reserved(word)) {
    (OtherStyle, words.blocks.contains(word), false)
  } else if words.atoms.contains(word) {
    (OtherStyle, false, false)
  } else {
    (Variable, false, false)
  }
  let opener : Opener = match word {
    "switch" => Switch
    "namespace" => Namespace
    "template" => Template
    _ if c == '@' => AtWord
    _ => Ordinary
  }
  self.token(pos, end, style, block~, def~, opener~)
  end
}

///|
fn is_ascii_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// C's reserved names: `__x` and `_X`.
fn is_reserved(word : StringView) -> Bool {
  word.length() >= 2 &&
  word[0] == '_' &&
  (word[1] == '_' || word[1] is ('A'..<='Z'))
}

///|
/// Upstream's `isIdentifierChar`, from `from` up to `limit`.
fn Scan::name_end(self : Scan, from : Int32, limit : Int32) -> Int32 {
  let mut end = from
  while end < limit {
    let c = self.text[end]
    guard is_ascii_word(c) ||
      c == '$' ||
      c >= 0xa1 ||
      (self.rules.tilde && c == '~') else {
      break
    }
    end += 1
  }
  end
}

///|
fn Scan::is_operator(self : Scan, c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '%' | '=' | '<' | '>' | '!' | '?' | '|' | '/') ||
  (match self.rules.operators {
    UsualOperators => false
    ScalaOperators => c is ('#' | ':' | '@')
    CeylonOperators => c is ('^' | '~' | ':')
  })
}

///|
fn Scan::is_number_start(self : Scan, c : UInt16) -> Bool {
  match self.rules.numbers {
    CeylonNumbers => c is ('0'..<='9' | '#' | '$')
    _ => c is ('0'..<='9' | '.')
  }
}

///|
/// The end of the dialect's number regular expression at `pos`, or `pos`
/// when it does not match.
fn Scan::number_end(self : Scan, pos : Int32, limit : Int32) -> Int32 {
  let text = self.text
  let at = (i : Int32) => if i < limit { Some(text[i]) } else { None }
  let run = (from : Int32, ok : (UInt16) -> Bool) => {
    let mut i = from
    while i < limit && ok(text[i]) {
      i += 1
    }
    i
  }
  let digit = (c : UInt16) => c is ('0'..<='9')
  let numbers = self.rules.numbers
  if numbers is CeylonNumbers {
    // #[\da-fA-F_]+ | \$[01_]+ | [\d_]+[kMGTPmunpf]? (case-insensitive)
    return match text[pos] {
      '#' => {
        let end = run(pos + 1, c => is_hex(c) || c == '_')
        if end > pos + 1 {
          end
        } else {
          pos
        }
      }
      '$' => {
        let end = run(pos + 1, c => c is ('0' | '1' | '_'))
        if end > pos + 1 {
          end
        } else {
          pos
        }
      }
      _ => {
        let end = run(pos, c => digit(c) || c == '_')
        if at(end)
          is Some(
            'k'
            | 'm'
            | 'g'
            | 't'
            | 'p'
            | 'u'
            | 'n'
            | 'f'
            | 'K'
            | 'M'
            | 'G'
            | 'T'
            | 'P'
            | 'U'
            | 'N'
            | 'F',
          ) {
          end + 1
        } else {
          end
        }
      }
    }
  }
  let underscores = numbers is (Underscored | KotlinNumbers | DartNumbers)
  let grouped = (ok : (UInt16) -> Bool) => {
    (c : UInt16) => ok(c) || (underscores && c == '_')
  }
  let suffix = (end : Int32) => {
    match numbers {
      // (ul?|l|f)?
      KotlinNumbers =>
        match at(end) {
          Some('u' | 'U') =>
            if at(end + 1) is Some('l' | 'L') {
              end + 2
            } else {
              end + 1
            }
          Some('l' | 'L' | 'f' | 'F') => end + 1
          _ => end
        }
      DartNumbers => end
      // (u|ll?|l|f)?
      _ =>
        match at(end) {
          Some('u' | 'U' | 'f' | 'F') => end + 1
          Some('l' | 'L') =>
            if at(end + 1) is Some('l' | 'L') {
              end + 2
            } else {
              end + 1
            }
          _ => end
        }
    }
  }
  // 0x[a-f\d]+ and 0b[01]+ (none in Dart).
  if text[pos] == '0' {
    if at(pos + 1) is Some('x' | 'X') {
      let end = run(pos + 2, grouped(is_hex))
      if end > pos + 2 {
        return suffix(end)
      }
    }
    if !(numbers is DartNumbers) && at(pos + 1) is Some('b' | 'B') {
      let end = run(pos + 2, grouped(c => c is ('0' | '1')))
      if end > pos + 2 {
        return suffix(end)
      }
    }
  }
  // \d+\.?\d* | \.\d+, then an exponent.
  let mut end = run(pos, grouped(digit))
  if end > pos {
    match numbers {
      KotlinNumbers =>
        if at(end) == Some('.') && at(end + 1) is Some('0'..<='9') {
          end = run(end + 1, digit)
        }
      _ => {
        if at(end) == Some('.') {
          end += 1
        }
        end = run(
          end,
          if numbers is DartNumbers {
            grouped(digit)
          } else {
            digit
          },
        )
      }
    }
  } else if text[pos] == '.' &&
    at(pos + 1) is Some(c) &&
    (digit(c) || (numbers is DartNumbers && c == '_')) {
    end = run(
      pos + 1,
      if numbers is DartNumbers {
        grouped(digit)
      } else {
        digit
      },
    )
  } else {
    return pos
  }
  if at(end) is Some('e' | 'E') {
    let mut from = end + 1
    if at(from) is Some('+' | '-') {
      from += 1
    }
    let exponent = run(from, grouped(digit))
    if exponent > from {
      end = exponent
    }
  }
  suffix(end)
}

///|
/// Upstream's `pushContext`.
fn Scan::push(self : Scan, kind : Context, column : Int32) -> Unit {
  let base = match self.frames.top() {
    Some({ kind: Statement(_), base, .. }) if !(kind is Statement(_)) => base
    _ => self.indented
  }
  self.frames = self.frames.push(
    @syntax.Frame::new(kind, base~, column~, aligned=false),
  )
  self.pending = true
}

///|
fn with_aligned(
  frame : @syntax.Frame[Context],
  aligned : Bool,
) -> @syntax.Frame[Context] {
  @syntax.Frame::new(frame.kind, base=frame.base, column=frame.column, aligned~)
}

///|
/// Upstream's `popContext`: closing a bracket restores the indentation of
/// the line that opened it.
fn Scan::pop(self : Scan) -> Unit {
  if self.frames.top() is Some({ kind: Block | Parens | Squares, base, .. }) {
    self.indented = base
  }
  self.frames = self.frames.pop()
  self.pending = false
}

///|
fn Scan::pop_statements(self : Scan) -> Unit {
  while self.frames.top() is Some({ kind: Statement(_), .. }) {
    self.pop()
  }
}

///|
/// Upstream's `token` after the token is cut: alignment, the context
/// stack, `prevToken` and, at the end of the line, `typeAtEndOfLine`.
/// `block` says the word starts a statement inside a statement; `def`
/// that it is a defining keyword.
fn Scan::token(
  self : Scan,
  start : Int32,
  end : Int32,
  style : Style,
  block~ : Bool = false,
  def~ : Bool = false,
  opener~ : Opener = Ordinary,
) -> Unit {
  if self.pending {
    if self.frames.top() is Some(top) {
      self.frames = self.frames.pop().push(with_aligned(top, true))
    }
    self.pending = false
  }
  let punct = if style is Punct(c) { Some(c) } else { None }
  match punct {
    Some(';' | ':') => self.pop_statements()
    Some(',') if self.blank_after(end) => self.pop_statements()
    Some('{') => self.push(Block, self.column_of(start))
    Some('[') => self.push(Squares, self.column_of(start))
    Some('(') => self.push(Parens, self.column_of(start))
    Some('}') => {
      self.pop_statements()
      if self.frames.top() is Some({ kind: Block, .. }) {
        self.pop()
      }
      self.pop_statements()
    }
    _ =>
      match self.frames.top() {
        Some(top) if closes(punct, top.kind) => self.pop()
        Some({ kind: Block | Top, .. }) if self.rules.statements =>
          self.push(Statement(opener), self.column_of(start))
        Some({ kind: Statement(_), .. }) if self.rules.statements && block =>
          self.push(Statement(opener), self.column_of(start))
        _ => ()
      }
  }
  let mut style = style
  if style is Variable && self.prev is Def {
    style = Def
  }
  if self.rules.ceylon {
    if style is (Variable | Type) && self.prev is Punct('.') {
      style = OtherStyle
    } else if style is Def {
      style = Variable
    }
  }
  self.prev = if def { Def } else { style }
  self.start_of_line = false
  if end == self.text.length() {
    self.end_of_line(start)
  }
}

///|
/// `/^\s*(?:\/\/.*)?$/` after `end`: only whitespace or a line comment
/// follows.
fn Scan::blank_after(self : Scan, end : Int32) -> Bool {
  let text = self.text
  let mut i = end
  while i < text.length() && is_space(text[i]) {
    i += 1
  }
  if i == text.length() {
    return true
  }
  guard starts(text, i, "//") else { return false }
  for k in (i + 2)..<text.length() {
    if is_line_break(text[k]) {
      return false
    }
  }
  true
}

///|
/// Upstream's `maybeEOL` for a line ending in a token that starts at
/// `start`.
fn Scan::end_of_line(self : Scan, start : Int32) -> Unit {
  guard self.rules.type_first && is_top_scope(self.frames) else { return }
  self.type_line = self.prev is (Variable | Type) ||
    ends_like_type(self.text) ||
    (self.type_line && self.column_of(start) == self.indent)
}

///|
/// `/\S(?:[^- ]>|[*\]])\s*$|\*$/`: the line ends in `T>`, `T*` or `T[]`,
/// or in `*`.
fn ends_like_type(text : StringView) -> Bool {
  let n = text.length()
  if n > 0 && text[n - 1] == '*' {
    return true
  }
  let mut e = n
  while e > 0 && is_space(text[e - 1]) {
    e -= 1
  }
  if e >= 2 && text[e - 1] is ('*' | ']') && !is_space(text[e - 2]) {
    return true
  }
  e >= 3 &&
  text[e - 1] == '>' &&
  !(text[e - 2] is ('-' | ' ')) &&
  !is_space(text[e - 3])
}
