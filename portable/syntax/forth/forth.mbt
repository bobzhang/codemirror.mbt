///|
/// Forth as a `Mode[Unit]`. A Forth line is a sequence of words separated
/// by spaces. `\` comments, `( ... )` comments and `S" ..."` strings end with
/// their line, and the name a defining word introduces is on the same line,
/// so every line starts afresh. Words compare case-insensitively.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("forth", initial=(), tokenize_line~)
}

///|
/// The Forth mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let builtin_word : @syntax.Tag = function.add(Builtin)

///|
/// What a word does to the word after it.
priv enum Next {
  /// Nothing: the next word is an ordinary word.
  Plain
  /// `:` defines a word.
  DefineFunction
  /// `VARIABLE`, `CREATE` and the like define a data word.
  DefineVariable
  /// `CONSTANT` and `VALUE` define a constant.
  DefineConstant
  /// `'`, `[']` and `POSTPONE` name a word without running it.
  Quote
}

///|
/// Control-flow and defining words, uppercased.
fn keyword_next(upper : String) -> Next? {
  match upper {
    ":" => Some(DefineFunction)
    "VARIABLE" | "2VARIABLE" | "FVARIABLE" | "CREATE" | "DEFER" | "BUFFER:" =>
      Some(DefineVariable)
    "CONSTANT" | "2CONSTANT" | "FCONSTANT" | "VALUE" | "2VALUE" =>
      Some(DefineConstant)
    "'" | "[']" | "POSTPONE" | "[COMPILE]" | "IS" | "TO" | "ACTION-OF" =>
      Some(Quote)
    ";"
    | ":NONAME"
    | "["
    | "]"
    | "DOES>"
    | "IMMEDIATE"
    | "RECURSE"
    | "IF"
    | "ELSE"
    | "THEN"
    | "BEGIN"
    | "WHILE"
    | "REPEAT"
    | "UNTIL"
    | "AGAIN"
    | "DO"
    | "?DO"
    | "LOOP"
    | "+LOOP"
    | "UNLOOP"
    | "LEAVE"
    | "EXIT"
    | "CASE"
    | "OF"
    | "ENDOF"
    | "ENDCASE"
    | "[IF]"
    | "[ELSE]"
    | "[THEN]" => Some(Plain)
    _ => None
  }
}

///|
/// The words of the Forth 2012 core and its common word sets, uppercased.
let core_words : Set[String] = Set::from_iter(
  ("INVERT AND OR XOR 2* 2/ LSHIFT RSHIFT 0= = 0< < > U< MIN MAX" +
  " 2DROP 2DUP 2OVER 2SWAP ?DUP DEPTH DROP DUP OVER ROT SWAP >R R> R@" +
  " + - 1+ 1- ABS NEGATE S>D * M* UM* FM/MOD SM/REM UM/MOD */ */MOD / /MOD MOD" +
  " HERE , @ ! CELL+ CELLS C, C@ C! CHARS 2@ 2! ALIGN ALIGNED +! ALLOT" +
  " CHAR [CHAR] BL FIND EXECUTE COUNT LITERAL STATE >BODY" +
  " EVALUATE SOURCE >IN <# # #S #> HOLD SIGN BASE >NUMBER HEX DECIMAL FILL MOVE" +
  " . CR EMIT SPACE SPACES TYPE U. .R U.R ACCEPT TRUE FALSE <> U> 0<> 0>" +
  " NIP TUCK ROLL PICK 2>R 2R@ 2R> WITHIN UNUSED MARKER I J COMPILE," +
  " SAVE-INPUT RESTORE-INPUT PAD ERASE 2LITERAL DNEGATE" +
  " D- D+ D0< D0= D2* D2/ D< D= DMAX DMIN D>S DABS M+ M*/ D. D.R 2ROT DU<" +
  " CATCH THROW FREE RESIZE ALLOCATE CS-PICK CS-ROLL" +
  " GET-CURRENT SET-CURRENT FORTH-WORDLIST GET-ORDER SET-ORDER" +
  " PREVIOUS SEARCH-WORDLIST WORDLIST ALSO ONLY FORTH DEFINITIONS ORDER" +
  " -TRAILING /STRING SEARCH COMPARE CMOVE CMOVE> BLANK SLITERAL" +
  " KEY KEY? WORD PARSE PARSE-NAME REFILL QUIT ABORT BYE ? DUMP SEE WORDS")
  .split(" ")
  .map(word => word.to_owned()),
)

///|
/// Whether `word` is a number: decimal, `$hex`, `#decimal`, `%binary`,
/// `0x` hex, a double ending in `.`, a float, or a `'c'` character.
fn is_number(word : StringView) -> Bool {
  lexmatch word {
    re"^-?[0-9]+\.?$" => true
    re"^[$#%]-?[0-9a-fA-F]+\.?$" => word[0] != '%' || is_binary(word[1:])
    re"^-?0[xX][0-9a-fA-F]+$" => true
    re"^[+\-]?[0-9]+(?:\.[0-9]*)?[eE][+\-]?[0-9]*$" => true
    re"^'.'$" => true
    _ => false
  }
}

///|
fn is_binary(digits : StringView) -> Bool {
  for c in digits {
    if !(c is ('0' | '1' | '-' | '.')) {
      return false
    }
  }
  true
}

///|
/// The end of the word that starts at `from`.
fn word_end(line : StringView, from : Int32) -> Int32 {
  for i in from..<line.length() {
    if line[i] is (' ' | '\t') {
      return i
    }
  }
  line.length()
}

///|
/// The offset just past the first `close` at or after `from`, or the line
/// end.
fn through(line : StringView, from : Int32, close : UInt16) -> Int32 {
  for i in from..<line.length() {
    if line[i] == close {
      return i + 1
    }
  }
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  let mut next : Next = Plain
  for at = 0; at < line.length(); {
    if line[at] is (' ' | '\t') {
      continue at + 1
    }
    let end = word_end(line, at)
    let word = line[at:end]
    let upper = word.to_owned().to_upper()
    // The word after a defining word is a name, whatever it spells.
    match next {
      DefineFunction => {
        sink.push(at, end, function.add(Declaration))
        next = Plain
        continue end
      }
      DefineVariable => {
        sink.push(at, end, variable.add(Declaration))
        next = Plain
        continue end
      }
      DefineConstant => {
        sink.push(at, end, variable.add(Declaration).add(Readonly))
        next = Plain
        continue end
      }
      Quote => {
        let tag = if core_words.contains(upper) {
          builtin_word
        } else {
          function
        }
        sink.push(at, end, tag)
        next = Plain
        continue end
      }
      Plain => ()
    }
    match upper {
      "\\" => {
        sink.push(at, line.length(), comment)
        break
      }
      "(" => {
        let stop = through(line, end, ')')
        sink.push(at, stop, comment)
        continue stop
      }
      ".(" => {
        let stop = through(line, end, ')')
        sink.push(at, stop, string)
        continue stop
      }
      "S\"" | ".\"" | "C\"" | "ABORT\"" | "S\\\"" => {
        let stop = through(line, end, '"')
        sink.push(at, stop, string)
        continue stop
      }
      _ => ()
    }
    if keyword_next(upper) is Some(after) {
      sink.push(at, end, keyword)
      next = after
    } else if core_words.contains(upper) {
      sink.push(at, end, builtin_word)
    } else if is_number(word) {
      sink.push(at, end, number)
    } else {
      sink.push(at, end, variable)
    }
    continue end
  }
}
