// Forth mode (port of mode/forth/forth.js).

///|
using @js {type RegExp}

///|
let core_words : Map[String, Unit] = {
  let m = Map([])
  for
    w in @js.str_split(
      "INVERT AND OR XOR 2* 2/ LSHIFT RSHIFT 0= = 0< < > U< MIN MAX" +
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
      " -TRAILING /STRING SEARCH COMPARE CMOVE CMOVE> BLANK SLITERAL",
      " ",
    ) {
    m[w] = ()
  }
  m
}

///|
let immediate_words : Map[String, Unit] = {
  let m = Map([])
  for
    w in @js.str_split(
      "IF ELSE THEN BEGIN WHILE REPEAT UNTIL RECURSE [IF] [ELSE] [THEN] ?DO DO LOOP +LOOP UNLOOP LEAVE EXIT AGAIN CASE OF ENDOF ENDCASE",
      " ",
    ) {
    m[w] = ()
  }
  m
}

///|
let compile_start_re : RegExp = RegExp::new("^(\\]|:NONAME)(\\s|$)", flags="i")

///|
let colon_def_re : RegExp = RegExp::new("^(\\:)\\s+(\\S+)(\\s|$)+")

///|
let var_def_re : RegExp = RegExp::new(
  "^(VARIABLE|2VARIABLE|CONSTANT|2CONSTANT|CREATE|POSTPONE|VALUE|WORD)\\s+(\\S+)(\\s|$)+",
  flags="i",
)

///|
let tick_re : RegExp = RegExp::new("^(\\'|\\[\\'\\])\\s+(\\S+)(\\s|$)+")

///|
let compile_end_space_re : RegExp = RegExp::new("^(\\;|\\[)(\\s)")

///|
let compile_end_eol_re : RegExp = RegExp::new("^(\\;|\\[)($)")

///|
let postpone_re : RegExp = RegExp::new("^(POSTPONE)\\s+\\S+(\\s|$)+")

///|
let word_re : RegExp = RegExp::new("^(\\S+)(\\s+|$)")

///|
/// `word - 0xfffffffff` is truthy in JavaScript (the original's number test).
extern "js" fn number_like(s : String) -> Bool = "(s) => !!(s - 0xfffffffff)"

///|
priv struct ForthState {
  /// "" (interpretation) or " compilation"
  mut state : String
  word_list : Array[String]
}

///|
impl @mode.ModeState for ForthState with fn copy(self) {
  { ..self, word_list: self.word_list.copy(), }
}

///|
impl @mode.ModeState for ForthState with fn token(self, stream) {
  let stt = self
  if stream.eat_space() {
    return None
  }
  if stt.state == "" {
    // interpretation
    if stream.matches(compile_start_re) {
      stt.state = " compilation"
      return Some("builtin compilation")
    }
    match stream.match_re(colon_def_re) {
      Some(mat) => {
        stt.word_list.push(@js.to_upper(mat.group(2).unwrap_or("")))
        stt.state = " compilation"
        return Some("def" + stt.state)
      }
      None => ()
    }
    match stream.match_re(var_def_re) {
      Some(mat) => {
        stt.word_list.push(@js.to_upper(mat.group(2).unwrap_or("")))
        return Some("def" + stt.state)
      }
      None => ()
    }
    if stream.matches(tick_re) {
      return Some("builtin" + stt.state)
    }
  } else {
    // compilation
    if stream.matches(compile_end_space_re) {
      stt.state = ""
      stream.back_up(1)
      return Some("builtin compilation")
    }
    if stream.matches(compile_end_eol_re) {
      stt.state = ""
      return Some("builtin compilation")
    }
    if stream.matches(postpone_re) {
      return Some("builtin")
    }
  }
  // dynamic wordlist
  match stream.match_re(word_re) {
    Some(mat) => {
      let w = mat.group(1).unwrap_or("")
      let upper = @js.to_upper(w)
      if stt.word_list.contains(upper) {
        return Some("variable" + stt.state)
      }
      // comments
      if w == "\\" {
        stream.skip_to_end()
        return Some("comment" + stt.state)
      }
      // core words
      if core_words.contains(upper) {
        return Some("builtin" + stt.state)
      }
      if immediate_words.contains(upper) {
        return Some("keyword" + stt.state)
      }
      if w == "(" {
        ignore(stream.eat_while_fn(s => s != ")"))
        ignore(stream.eat(")"))
        return Some("comment" + stt.state)
      }
      // strings
      if w == ".(" {
        ignore(stream.eat_while_fn(s => s != ")"))
        ignore(stream.eat(")"))
        return Some("string" + stt.state)
      }
      if w == "S\"" || w == ".\"" || w == "C\"" {
        ignore(stream.eat_while_fn(s => s != "\""))
        ignore(stream.eat("\""))
        return Some("string" + stt.state)
      }
      // numbers
      if number_like(w) {
        return Some("number" + stt.state)
      }
      Some("atom" + stt.state)
    }
    None => None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("forth", (_, _) => {
    @mode.Mode::new("forth", _ => {
      let st : ForthState = { state: "", word_list: [], }
      st
    })
  })
  @mode.define_mime("text/x-forth", @mode.ModeSpec::new("forth"))
}

///|
fn init {
  register()
}
