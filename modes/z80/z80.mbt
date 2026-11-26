// Z80 assembly mode (port of mode/z80/z80.js).

///|
using @js {type RegExp}

///|
fn rei(s : String) -> RegExp {
  RegExp::new(s, flags="i")
}

///|
let variables1 : RegExp = rei("^(af?|bc?|c|de?|e|hl?|l|i[xy]?|r|sp)\\b")

///|
let variables2 : RegExp = rei("^(n?[zc]|p[oe]?|m)\\b")

///|
let errors : RegExp = rei("^([hl][xy]|i[xy][hl]|slia|sll)\\b")

///|
let numbers : RegExp = rei("^([\\da-f]+h|[0-7]+o|[01]+b|\\d+d?)\\b")

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let char_re : RegExp = RegExp::new("\\\\?.'")

///|
let hex_re : RegExp = rei("[\\da-f]")

///|
let bin_re : RegExp = RegExp::new("[01]")

///|
priv struct Z80State {
  ez80 : Bool
  keywords1 : RegExp
  keywords2 : RegExp
  mut context : Int32
}

///|
impl @mode.ModeState for Z80State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for Z80State with fn token(self, stream) {
  let state = self
  if stream.column() == 0 {
    state.context = 0
  }
  if stream.eat_space() {
    return None
  }
  if stream.eat_while_re(word_re) {
    if state.ez80 && stream.eat(".") is Some(_) {
      ignore(stream.eat_while_re(word_re))
    }
    let w = stream.current()
    if stream.indentation() != 0 {
      if (state.context == 1 || state.context == 4) && variables1.matches(w) {
        state.context = 4
        return Some("var2")
      }
      if state.context == 2 && variables2.matches(w) {
        state.context = 4
        return Some("var3")
      }
      if state.keywords1.matches(w) {
        state.context = 1
        return Some("keyword")
      } else if state.keywords2.matches(w) {
        state.context = 2
        return Some("keyword")
      } else if state.context == 4 && numbers.matches(w) {
        return Some("number")
      }
      if errors.matches(w) {
        return Some("error")
      }
    } else if stream.matches(numbers) {
      return Some("number")
    } else {
      return None
    }
  } else if stream.eat(";") is Some(_) {
    stream.skip_to_end()
    return Some("comment")
  } else if stream.eat("\"") is Some(_) {
    while stream.next() is Some(w) {
      if w == "\"" {
        break
      }
      if w == "\\" {
        ignore(stream.next())
      }
    }
    return Some("string")
  } else if stream.eat("'") is Some(_) {
    if stream.matches(char_re) {
      return Some("number")
    }
  } else if stream.eat(".") is Some(_) ||
    (stream.sol() && stream.eat("#") is Some(_)) {
    state.context = 5
    if stream.eat_while_re(word_re) {
      return Some("def")
    }
  } else if stream.eat("$") is Some(_) {
    if stream.eat_while_re(hex_re) {
      return Some("number")
    }
  } else if stream.eat("%") is Some(_) {
    if stream.eat_while_re(bin_re) {
      return Some("number")
    }
  } else {
    ignore(stream.next())
  }
  None
}

///|
pub fn z80_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let ez80 = spec.get_bool("ez80")
  let (keywords1, keywords2) = if ez80 {
    (
      rei(
        "^(exx?|(ld|cp)([di]r?)?|[lp]ea|pop|push|ad[cd]|cpl|daa|dec|inc|neg|sbc|sub|and|bit|[cs]cf|x?or|res|set|r[lr]c?a?|r[lr]d|s[lr]a|srl|djnz|nop|[de]i|halt|im|in([di]mr?|ir?|irx|2r?)|ot(dmr?|[id]rx|imr?)|out(0?|[di]r?|[di]2r?)|tst(io)?|slp)(\\.([sl]?i)?[sl])?\\b",
      ),
      rei("^(((call|j[pr]|rst|ret[in]?)(\\.([sl]?i)?[sl])?)|(rs|st)mix)\\b"),
    )
  } else {
    (
      rei(
        "^(exx?|(ld|cp|in)([di]r?)?|pop|push|ad[cd]|cpl|daa|dec|inc|neg|sbc|sub|and|bit|[cs]cf|x?or|res|set|r[lr]c?a?|r[lr]d|s[lr]a|srl|djnz|nop|rst|[de]i|halt|im|ot[di]r|out[di]?)\\b",
      ),
      rei("^(call|j[pr]|ret[in]?|b_?(call|jump))\\b"),
    )
  }
  @mode.Mode::new("z80", _ => {
    let st : Z80State = { ez80, keywords1, keywords2, context: 0, }
    st
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("z80", z80_mode)
  @mode.define_mime("text/x-z80", @mode.ModeSpec::new("z80"))
  @mode.define_mime("text/x-ez80", {
    name: "z80",
    options: { "ez80": Json::boolean(true) },
  })
}

///|
fn init {
  register()
}
