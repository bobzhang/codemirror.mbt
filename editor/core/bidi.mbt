// BIDI HELPERS

///|
fn iterate_bidi_sections(
  order : BidiOrder,
  from : Int32,
  to : Int32,
  f : (Int32, Int32, String, Int32) -> Unit,
) -> Unit {
  guard order is Parts(parts) else { return f(from, to, "ltr", 0) }
  let mut found = false
  for i, part in parts {
    if (part.from < to && part.to > from) || (from == to && part.to == from) {
      f(
        imax(part.from, from),
        imin(part.to, to),
        if part.level == 1 {
          "rtl"
        } else {
          "ltr"
        },
        i,
      )
      found = true
    }
  }
  if !found {
    f(from, to, "ltr", -1)
  }
}

///|
let bidi_other : Ref[Int32?] = { val: None, }

///|
fn get_bidi_part_at(
  order : Array[BidiSpan],
  ch : Int32,
  sticky : Sticky?,
) -> Int32? {
  let mut found = None
  bidi_other.val = None
  for i, cur in order {
    if cur.from < ch && cur.to > ch {
      return Some(i)
    }
    if cur.to == ch {
      if cur.from != cur.to && sticky == Some(Before) {
        found = Some(i)
      } else {
        bidi_other.val = Some(i)
      }
    }
    if cur.from == ch {
      if cur.from != cur.to && sticky != Some(Before) {
        found = Some(i)
      } else {
        bidi_other.val = Some(i)
      }
    }
  }
  match found {
    Some(_) => found
    None => bidi_other.val
  }
}

///|
let low_types : String = "bbbbbbbbbtstwsbbbbbbbbbbbbbbssstwNN%%%NNNNNN,N,N1111111111NNNNNNNLLLLLLLLLLLLLLLLLLLLLLLLLLNNNNNNLLLLLLLLLLLLLLLLLLLLLLLLLLNNNNbbbbbbsbbbbbbbbbbbbbbbbbbbbbbbbbb,N%%%%NNNNLNNNNN%%11NLNNN1LNNNNNLLLLLLLLLLLLLLLLLLLLLLLNLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLN"

///|
let arabic_types : String = "nnnnnnNNr%%r,rNNmmmmmmmmmmmrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrmmmmmmmmmmmmmmmmmmmmmnnnnnnnnnn%nnrrrmrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrmmmmmmmnNmmmmmmrrmmNmmmmrr1111111111"

///|
fn char_type(code : Int32) -> String {
  if code <= 0xf7 {
    char_at(low_types, code)
  } else if 0x590 <= code && code <= 0x5f4 {
    "R"
  } else if 0x600 <= code && code <= 0x6f9 {
    char_at(arabic_types, code - 0x600)
  } else if 0x6ee <= code && code <= 0x8ac {
    "r"
  } else if 0x2000 <= code && code <= 0x200b {
    "w"
  } else if code == 0x200c {
    "b"
  } else {
    "L"
  }
}

///|
let bidi_re : @js.RegExp = @js.RegExp::new(
  "[\\u0590-\\u05f4\\u0600-\\u06ff\\u0700-\\u08ac]",
)

///|
fn is_neutral(t : String) -> Bool {
  t == "s" || t == "t" || t == "w" || t == "N"
}

///|
fn is_strong(t : String) -> Bool {
  t == "L" || t == "R" || t == "r"
}

///|
fn counts_as_left(t : String) -> Bool {
  t == "L" || t == "b" || t == "1" || t == "n"
}

///|
fn counts_as_num(t : String) -> Bool {
  t == "1" || t == "n"
}

///|
let leading_space_re : @js.RegExp = @js.RegExp::new("^\\s+")

///|
let trailing_space_re : @js.RegExp = @js.RegExp::new("\\s+$")

///|
/// Bidirectional ordering algorithm (a partial implementation of
/// http://unicode.org/reports/tr9/tr9-13.html). Returns `Ltr` if the
/// characters are ordered as they appear, or the sections in visual order.
fn bidi_ordering(str : String, direction : String) -> BidiOrder {
  let outer_type = if direction == "ltr" { "L" } else { "R" }
  if str.length() == 0 || (direction == "ltr" && !bidi_re.matches(str)) {
    return Ltr
  }
  let len = str.length()
  let types = Array::makei(len, i => char_type(code_at(str, i)))
  // W1.
  let mut prev = outer_type
  for i in 0..<len {
    let ty = types[i]
    if ty == "m" {
      types[i] = prev
    } else {
      prev = ty
    }
  }
  // W2, W3.
  let mut cur = outer_type
  for i in 0..<len {
    let ty = types[i]
    if ty == "1" && cur == "r" {
      types[i] = "n"
    } else if is_strong(ty) {
      cur = ty
      if ty == "r" {
        types[i] = "R"
      }
    }
  }
  // W4.
  if len > 0 {
    let mut prev = types[0]
    for i in 1..<(len - 1) {
      let ty = types[i]
      if ty == "+" && prev == "1" && types[i + 1] == "1" {
        types[i] = "1"
      } else if ty == "," &&
        prev == types[i + 1] &&
        (prev == "1" || prev == "n") {
        types[i] = prev
      }
      prev = ty
    }
  }
  // W5, W6.
  let mut i = 0
  while i < len {
    let ty = types[i]
    if ty == "," {
      types[i] = "N"
    } else if ty == "%" {
      let mut end = i + 1
      while end < len && types[end] == "%" {
        end += 1
      }
      let replace = if (i != 0 && types[i - 1] == "!") ||
        (end < len && types[end] == "1") {
        "1"
      } else {
        "N"
      }
      for j in i..<end {
        types[j] = replace
      }
      i = end - 1
    }
    i += 1
  }
  // W7.
  let mut cur = outer_type
  for i in 0..<len {
    let ty = types[i]
    if cur == "L" && ty == "1" {
      types[i] = "L"
    } else if is_strong(ty) {
      cur = ty
    }
  }
  // N1, N2.
  let mut i = 0
  while i < len {
    if is_neutral(types[i]) {
      let mut end = i + 1
      while end < len && is_neutral(types[end]) {
        end += 1
      }
      let before = (if i != 0 { types[i - 1] } else { outer_type }) == "L"
      let after = (if end < len { types[end] } else { outer_type }) == "L"
      let replace = if before == after {
        if before {
          "L"
        } else {
          "R"
        }
      } else {
        outer_type
      }
      for j in i..<end {
        types[j] = replace
      }
      i = end - 1
    }
    i += 1
  }
  // Build up the order on the fly, without a levels array.
  let order : Array[BidiSpan] = []
  let mut i = 0
  while i < len {
    if counts_as_left(types[i]) {
      let start = i
      i += 1
      while i < len && counts_as_left(types[i]) {
        i += 1
      }
      order.push({ level: 0, from: start, to: i, })
    } else {
      let mut pos = i
      let mut at = order.length()
      let is_rtl = if direction == "rtl" { 1 } else { 0 }
      i += 1
      while i < len && types[i] != "L" {
        i += 1
      }
      let mut j = pos
      while j < i {
        if counts_as_num(types[j]) {
          if pos < j {
            order.insert(at, { level: 1, from: pos, to: j, })
            at += is_rtl
          }
          let nstart = j
          j += 1
          while j < i && counts_as_num(types[j]) {
            j += 1
          }
          order.insert(at, { level: 2, from: nstart, to: j, })
          at += is_rtl
          pos = j
        } else {
          j += 1
        }
      }
      if pos < i {
        order.insert(at, { level: 1, from: pos, to: i, })
      }
    }
  }
  if direction == "ltr" {
    if order[0].level == 1 {
      match leading_space_re.match_str(str) {
        Some(m) => {
          order[0].from = m.text().length()
          order.insert(0, { level: 0, from: 0, to: m.text().length(), })
        }
        None => ()
      }
    }
    if lst(order).level == 1 {
      match trailing_space_re.match_str(str) {
        Some(m) => {
          lst(order).to -= m.text().length()
          order.push({ level: 0, from: len - m.text().length(), to: len, })
        }
        None => ()
      }
    }
  }
  if direction == "rtl" {
    order.rev_in_place()
  }
  Parts(order)
}

///|
/// Get the bidi ordering for the given line (and cache it).
pub fn get_order(line : Line, direction : String) -> BidiOrder {
  match line.order {
    NotComputed => {
      let o = bidi_ordering(line.text, direction)
      line.order = o
      o
    }
    o => o
  }
}
