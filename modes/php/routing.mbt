///|
priv enum Pending {
  Quote(UInt16)
  Until(Int32, String?)
}

///|
priv struct Routing[P] {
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
fn[P] Routing::read(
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
      line.get(from + 1) == Some('>') &&
      slice_index(line, pos + 2) - from == 2 {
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
