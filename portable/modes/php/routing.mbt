///|
priv enum Pending {
  Quote(UInt16)
  Until(Int32, String?)
}

///|
/// Keep the active PHP child and pending HTML token when a host interleaves the modes.
struct Routing[P] {
  mut inside : Bool
  mut php : P?
  mut pending : Pending?
  in_token : (P) -> Bool
  at_top : (P) -> Bool
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
pub fn[P] Routing::read(
  self : Routing[P],
  line : String,
  pos : Int32,
  sol : Bool,
  start_php : () -> P,
  php_token : (P) -> (Int32, String?),
  html_token : () -> (Int32, String?),
  current : (Int32) -> StringView,
) -> (Int32, String?) {
  if sol && self.pending is Some(Until(_, _)) {
    self.pending = None
  }
  let from = slice_index(line, pos)
  if self.inside && self.php is Some(php) {
    if !(self.in_token)(php) &&
      line.get(from) == Some('?') &&
      line.get(from + 1) == Some('>') {
      self.inside = false
      if (self.at_top)(php) {
        self.php = None
      }
      return (pos + 2, Some("meta"))
    }
    return php_token(php)
  }
  if line.get(from) == Some('<') && line.get(from + 1) == Some('?') {
    let end = @lexer.take_while(line, from + 2, @lexer.ascii_word)
    self.inside = true
    if self.php is None {
      self.php = Some(start_php())
    }
    return (pos + (end - from), Some("meta"))
  }
  let (end, style) = match self.pending {
    Some(Quote(q)) => {
      let mut i = pos.max(0)
      while i < line.length() {
        i += 1
        if line[i - 1] == q {
          break
        }
      }
      (i, Some("string"))
    }
    Some(Until(next, style)) if pos < next => (next, style)
    _ => html_token()
  }
  self.pending = None
  let cur = current(end)
  if cur.find("<?") is Some(open) {
    if style == Some("string") &&
      cur.get(cur.length() - 1) is Some('"' | '\'' as quote) &&
      !cur.contains("?>") {
      self.pending = Some(Quote(quote))
    } else {
      self.pending = Some(Until(end, style))
    }
    return (end - (cur.length() - open), style)
  }
  (end, style)
}

///|
#alias(new, pending_deprecated="Use `Routing(...)` instead")
pub fn[P] Routing::Routing(
  php : P?,
  in_token~ : (P) -> Bool,
  at_top~ : (P) -> Bool,
) -> Routing[P] {
  { inside: php is Some(_), php, pending: None, in_token, at_top, }
}

///|
/// Copy the active child using its editor copy operation. An interrupted HTML token retains its remaining offset and style.
pub fn[P] Routing::copy_for_editor(
  self : Routing[P],
  copy : (P) -> P,
) -> Routing[P] {
  { ..self, php: self.php.map(copy), }
}

///|
pub fn[P] Routing::active(self : Routing[P]) -> P? {
  if self.inside {
    self.php
  } else {
    None
  }
}
