///|
let core_words : Set[String] = Set::from_iter(
  ("INVERT AND OR XOR 2* 2/ LSHIFT RSHIFT 0= = 0< < > U< MIN MAX" +
  " 2DROP 2DUP 2OVER 2SWAP ?DUP DEPTH DROP DUP OVER ROT SWAP >R R> R@" +
  " + - 1+ 1- ABS NEGATE S>D * M* UM* FM/MOD SM/REM UM/MOD */ */MOD / /MOD MOD" +
  " HERE , @ ! CELL+ CELLS C, C@ C! CHARS 2@ 2! ALIGN ALIGNED +! ALLOT" +
  " CHAR [CHAR] [ ] BL FIND EXECUTE IMMEDIATE COUNT LITERAL STATE ; DOES> >BODY" +
  " EVALUATE SOURCE >IN <# # #S #> HOLD SIGN BASE >NUMBER HEX DECIMAL FILL MOVE" +
  " . CR EMIT SPACE SPACES TYPE U. .R U.R ACCEPT TRUE FALSE <> U> 0<> 0>" +
  " NIP TUCK ROLL PICK 2>R 2R@ 2R> WITHIN UNUSED MARKER I J TO COMPILE, [COMPILE]" +
  " SAVE-INPUT RESTORE-INPUT PAD ERASE 2LITERAL DNEGATE" +
  " D- D+ D0< D0= D2* D2/ D< D= DMAX DMIN D>S DABS M+ M*/ D. D.R 2ROT DU<" +
  " CATCH THROW FREE RESIZE ALLOCATE CS-PICK CS-ROLL" +
  " GET-CURRENT SET-CURRENT FORTH-WORDLIST GET-ORDER SET-ORDER" +
  " PREVIOUS SEARCH-WORDLIST WORDLIST FIND ALSO ONLY FORTH DEFINITIONS ORDER" +
  " -TRAILING /STRING SEARCH COMPARE CMOVE CMOVE> BLANK SLITERAL")
  .split(" ")
  .map(word => word.to_owned()),
)

///|
let immediate_words : Set[String] = Set::from_iter(
  "IF ELSE THEN BEGIN WHILE REPEAT UNTIL RECURSE [IF] [ELSE] [THEN] ?DO DO LOOP +LOOP UNLOOP LEAVE EXIT AGAIN CASE OF ENDOF ENDCASE"
  .split(" ")
  .map(word => word.to_owned()),
)

///|
struct State {
  mut compiling : Bool
  words : Set[String]
}

///|
/// Begin interpreting a Forth document with an empty user dictionary.
/// Word names use Unicode 18 full uppercase mapping on every backend.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { compiling: false, words: Set([]), }
}

///|
fn word_end(line : String, start : Int32) -> Int32 {
  @lexer.take_while(line, start, u => !@tokenizer.is_space(u))
}

///|
/// The original ASCII keyword regexps use JavaScript's non-Unicode /i.
/// Inspect only this token's units, including in a view of a long editor line.
fn ascii_word(word : StringView) -> Bool {
  for i in 0..<word.length() {
    if word[i] > 127 {
      return false
    }
  }
  true
}

///|
fn through(line : String, pos : Int32, close : UInt16) -> Int32 {
  guard pos >= 0 else { return pos }
  let end = @lexer.take_while(line, pos, u => u != close)
  (end + 1).min(line.length())
}

///|
/// Decide whether a syntactically valid decimal rounds to the excluded value.
/// Only positive values with 11 integer digits can round to 68719476735.
/// Moving the decimal point before parsing also handles huge, cancelling
/// exponents without relying on the floating-point parser's exponent limit.
fn is_excluded_decimal(word : StringView) -> Bool {
  guard word[0] != '-' else { return false }
  let unsigned = word.trim_start(chars="+")
  let mantissa_end = unsigned
    .find_by(c => c is ('e' | 'E'))
    .unwrap_or(unsigned.length())
  let mantissa = unsigned[:mantissa_end]
  guard mantissa.find_by(c => c is ('1'..<='9')) is Some(first) else {
    return false
  }
  let point = mantissa.find(".").unwrap_or(mantissa.length())
  let integer_digits = point - first + (if point < first { 1 } else { 0 })
  let exponent = if mantissa_end == unsigned.length() {
    0L
  } else {
    @string.parse_int64(unsigned[mantissa_end + 1:], radix=10) catch {
      _ => return false
    }
  }
  guard exponent == 11L - integer_digits.to_int64() else { return false }
  let fraction = mantissa[first + 1:].replace(old=".", new="")
  let leading = mantissa[first:first + 1]
  let normalized = "\{leading}.\{fraction}e10"
  try @string.parse_double(normalized) == 68719476735.0 catch {
    _ => false
  }
}

///|
/// Upstream classifies by the truthiness of Number(word) - 0xfffffffff.
/// Validate JavaScript number syntax before parsing; overflows still count.
fn number_like(word : StringView) -> Bool {
  match word {
    "Infinity" | "+Infinity" | "-Infinity" => return true
    _ => ()
  }
  guard word[0] is ('0'..<='9' | '+' | '-' | '.') else { return false }
  let radix = lexmatch word {
    re"^0[xX][0-9a-fA-F]+$" => 16
    re"^0[oO][0-7]+$" => 8
    re"^0[bB][01]+$" => 2
    re"^[+\-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+\-]?[0-9]+)?$" =>
      return !is_excluded_decimal(word)
    _ => return false
  }
  try @string.parse_uint64(word[2:], radix~) != 0xfffffffffUL catch {
    _ => true
  }
}

///|
/// Advance the raw UTF-16 cursor by one Forth token.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  // StringStream.match scans slice(pos), but advances its original cursor.
  let start = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  guard start < line.length() else { return (pos, None) }
  if @tokenizer.is_space(line[start]) {
    return (
      if pos < 0 {
        pos
      } else {
        @tokenizer.whitespace_end(line, start)
      },
      None,
    )
  }
  let end = word_end(line, start)
  let next = @tokenizer.whitespace_end(line, end)
  let offset = pos - start
  // A nested stream may enter a well-formed line on its low surrogate.
  // Keep the raw bounds: full Unicode uppercasing preserves unpaired units.
  let word = line.unsafe_view(start~, end~)
  let upper = @case_mapping.uppercase(word)
  if self.compiling {
    if word is (";" | "[") {
      self.compiling = false
      return (offset + end, Some("builtin compilation"))
    }
  } else if upper is ("]" | ":NONAME") && ascii_word(word) {
    self.compiling = true
    return (offset + (end + 1).min(line.length()), Some("builtin compilation"))
  }
  if next < line.length() {
    let named = if self.compiling {
      word == "POSTPONE"
    } else {
      match upper {
        ":"
        | "'"
        | "[']"
        | "VARIABLE"
        | "2VARIABLE"
        | "CONSTANT"
        | "2CONSTANT"
        | "CREATE"
        | "POSTPONE"
        | "VALUE"
        | "WORD" => ascii_word(word)
        _ => false
      }
    }
    if named {
      let name_end = word_end(line, next)
      let after = offset + @tokenizer.whitespace_end(line, name_end)
      if self.compiling || word is ("'" | "[']") {
        return (after, Some("builtin"))
      }
      self.words.insert(@case_mapping.uppercase(line[next:name_end]))
      self.compiling = word == ":"
      return (
        after,
        Some(if self.compiling { "def compilation" } else { "def" }),
      )
    }
  }
  let after = offset + next
  let (finish, style) = if self.words.contains(upper) {
    (after, "variable")
  } else if core_words.contains(upper) {
    (after, "builtin")
  } else if immediate_words.contains(upper) {
    (after, "keyword")
  } else {
    match word {
      "\\" => (line.length(), "comment")
      "(" => (through(line, after, ')'), "comment")
      ".(" => (through(line, after, ')'), "string")
      "S\"" | ".\"" | "C\"" => (through(line, after, '"'), "string")
      _ => (after, if number_like(word) { "number" } else { "atom" })
    }
  }
  (finish, Some(if self.compiling { style + " compilation" } else { style }))
}

///|
/// Tokenize one line, retaining the dictionary and compilation state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => self.read_code_unit(line, pos)).collect()
}

///|
/// Return line-relative UTF-16 spans for a Forth document.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, words: self.words.copy(), }
}
