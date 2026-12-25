///|
/// APL's primitive glyphs have distinct monadic and dyadic highlighting names.
/// The upstream style includes "null" when the selected form has no name.
let functions : Map[UInt16, (String, String)] = {
  '+': ("function apl-conjugate", "function apl-add"),
  '−': ("function apl-negate", "function apl-subtract"),
  '×': ("function apl-signOf", "function apl-multiply"),
  '÷': ("function apl-reciprocal", "function apl-divide"),
  '⌈': ("function apl-ceiling", "function apl-greaterOf"),
  '⌊': ("function apl-floor", "function apl-lesserOf"),
  '∣': ("function apl-absolute", "function apl-residue"),
  '⍳': ("function apl-indexGenerate", "function apl-indexOf"),
  '?': ("function apl-roll", "function apl-deal"),
  '⋆': ("function apl-exponentiate", "function apl-toThePowerOf"),
  '⍟': ("function apl-naturalLog", "function apl-logToTheBase"),
  '○': ("function apl-piTimes", "function apl-circularFuncs"),
  '!': ("function apl-factorial", "function apl-binomial"),
  '⌹': ("function apl-matrixInverse", "function apl-matrixDivide"),
  '<': ("function apl-null", "function apl-lessThan"),
  '≤': ("function apl-null", "function apl-lessThanOrEqual"),
  '=': ("function apl-null", "function apl-equals"),
  '>': ("function apl-null", "function apl-greaterThan"),
  '≥': ("function apl-null", "function apl-greaterThanOrEqual"),
  '≠': ("function apl-null", "function apl-notEqual"),
  '≡': ("function apl-depth", "function apl-match"),
  '≢': ("function apl-null", "function apl-notMatch"),
  '∈': ("function apl-enlist", "function apl-membership"),
  '⍷': ("function apl-null", "function apl-find"),
  '∪': ("function apl-unique", "function apl-union"),
  '∩': ("function apl-null", "function apl-intersection"),
  '∼': ("function apl-not", "function apl-without"),
  '∨': ("function apl-null", "function apl-or"),
  '∧': ("function apl-null", "function apl-and"),
  '⍱': ("function apl-null", "function apl-nor"),
  '⍲': ("function apl-null", "function apl-nand"),
  '⍴': ("function apl-shapeOf", "function apl-reshape"),
  ',': ("function apl-ravel", "function apl-catenate"),
  '⍪': ("function apl-null", "function apl-firstAxisCatenate"),
  '⌽': ("function apl-reverse", "function apl-rotate"),
  '⊖': ("function apl-axis1Reverse", "function apl-axis1Rotate"),
  '⍉': ("function apl-transpose", "function apl-null"),
  '↑': ("function apl-first", "function apl-take"),
  '↓': ("function apl-null", "function apl-drop"),
  '⊂': ("function apl-enclose", "function apl-partitionWithAxis"),
  '⊃': ("function apl-diclose", "function apl-pick"),
  '⌷': ("function apl-null", "function apl-index"),
  '⍋': ("function apl-gradeUp", "function apl-null"),
  '⍒': ("function apl-gradeDown", "function apl-null"),
  '⊤': ("function apl-encode", "function apl-null"),
  '⊥': ("function apl-decode", "function apl-null"),
  '⍕': ("function apl-format", "function apl-formatByExample"),
  '⍎': ("function apl-execute", "function apl-null"),
  '⊣': ("function apl-stop", "function apl-left"),
  '⊢': ("function apl-pass", "function apl-right"),
}

///|
struct State {
  mut after_value : Bool
  mut after_function : Bool
}

///|
/// Start highlighting an APL document in monadic position.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { after_value: false, after_function: false, }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let ch = line.get(pos)
  let next = match ch {
    Some(c) => pos + width(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  match ch {
    Some(c) if @tokenizer.is_space(c) =>
      return (@tokenizer.whitespace_end(line, pos), None)
    Some('"' | '\'' as quote) => {
      let end = match line[next:].find_code_unit(quote) {
        Some(i) => next + i + 1
        None => line.length()
      }
      self.after_value = true
      return (end, Some("string"))
    }
    Some('[' | '{' | '(') => {
      self.after_value = false
      return (next, None)
    }
    Some(']' | '}' | ')') => {
      self.after_value = true
      return (next, None)
    }
    Some('⍬') => {
      self.after_value = false
      return (next, Some("niladic"))
    }
    Some('¯' | '0'..<='9') => {
      self.after_value = !self.after_function
      self.after_function = false
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    }
    Some('.') => return (next, Some("operator apl-innerProduct"))
    Some('/') => return (next, Some("operator apl-reduce"))
    Some('⌿') => return (next, Some("operator apl-reduce1Axis"))
    Some('⍀') => return (next, Some("operator apl-scan1Axis"))
    Some('¨') => return (next, Some("operator apl-each"))
    Some('⍣') => return (next, Some("operator apl-power"))
    Some('←') => return (next, Some("apl-arrow"))
    Some('#' | '⍝') => return (line.length(), Some("comment"))
    Some('∘') if line.get(next) == Some('.') =>
      return (next + 1, Some("function jot-dot"))
    Some(c) if functions.get(c) is Some((monadic, dyadic)) => {
      let style = if self.after_value { dyadic } else { monadic }
      self.after_function = true
      self.after_value = false
      return (next, Some(style))
    }
    _ => ()
  }
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '$')
  } else {
    next
  }
  self.after_value = true
  (end, Some("keyword"))
}

///|
/// Highlight one line, preserving the monadic or dyadic context between lines.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @apl.State::new().tokenize_line("+")[0].style,
///     Some("function apl-conjugate"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Highlight an APL document with line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@apl.tokenize("x\r\n+")[1][0].style, Some("function apl-add"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Advance one editor token at a raw UTF-16 cursor.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1)
}
