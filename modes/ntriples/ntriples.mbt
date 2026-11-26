// N-Triples / N-Quads mode (port of mode/ntriples/ntriples.js).

///|
#derive(Eq)
priv enum Location {
  PreSubject
  WritingSubUri
  WritingBnodeUri
  PrePred
  WritingPredUri
  PreObj
  WritingObjUri
  WritingObjBnode
  WritingObjLiteral
  WritingLitLang
  WritingLitType
  PostObj
  Error
}

///|
priv struct NtState {
  mut location : Location
}

///|
fn transit_state(state : NtState, c : String) -> Unit {
  let l = state.location
  state.location = match (l, c) {
    (PreSubject, "<") => WritingSubUri
    (PreSubject, "_") => WritingBnodeUri
    (PrePred, "<") => WritingPredUri
    (PreObj, "<") => WritingObjUri
    (PreObj, "_") => WritingObjBnode
    (PreObj, "\"") => WritingObjLiteral
    (WritingSubUri, ">") => PrePred
    (WritingBnodeUri, " ") => PrePred
    (WritingPredUri, ">") => PreObj
    (WritingObjUri, ">") => PostObj
    (WritingObjBnode, " ") => PostObj
    (WritingObjLiteral, "\"") => PostObj
    (WritingLitLang, " ") => PostObj
    (WritingLitType, ">") => PostObj
    (WritingObjLiteral, "@") => WritingLitLang
    (WritingObjLiteral, "^") => WritingLitType
    (PreSubject | PrePred | PreObj | PostObj, " ") => l
    (PostObj, ".") => PreSubject
    _ => Error
  }
}

///|
impl @mode.ModeState for NtState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for NtState with fn token(self, stream) {
  let state = self
  let ch = stream.next().unwrap_or("")
  if ch == "<" {
    transit_state(state, ch)
    ignore(stream.eat_while_fn(c => c != "#" && c != ">"))
    if stream.match_str("#", consume=false) {
      return Some("variable")
    }
    ignore(stream.next())
    transit_state(state, ">")
    return Some("variable")
  }
  if ch == "#" {
    ignore(stream.eat_while_fn(c => c != ">" && c != " "))
    return Some("variable-2")
  }
  if ch == ">" {
    transit_state(state, ">")
    return Some("variable")
  }
  if ch == "_" {
    transit_state(state, ch)
    ignore(stream.eat_while_fn(c => c != " "))
    ignore(stream.next())
    transit_state(state, " ")
    return Some("builtin")
  }
  if ch == "\"" {
    transit_state(state, ch)
    ignore(stream.eat_while_fn(c => c != "\""))
    ignore(stream.next())
    if stream.peek() != Some("@") && stream.peek() != Some("^") {
      transit_state(state, "\"")
    }
    return Some("string")
  }
  if ch == "@" {
    transit_state(state, "@")
    ignore(stream.eat_while_fn(c => c != " "))
    ignore(stream.next())
    transit_state(state, " ")
    return Some("string-2")
  }
  if ch == "^" {
    ignore(stream.next())
    transit_state(state, "^")
    ignore(stream.eat_while_fn(c => c != ">"))
    ignore(stream.next())
    transit_state(state, ">")
    return Some("variable")
  }
  if ch == " " || ch == "." {
    transit_state(state, ch)
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ntriples", (_, _) => {
    @mode.Mode::new("ntriples", _ => {
      let st : NtState = { location: PreSubject, }
      st
    })
  })
  for mime in ["application/n-triples", "application/n-quads", "text/n-triples"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("ntriples"))
  }
}

///|
fn init {
  register()
}
