///|
fn base_digit(c : UInt16, radix : Int32) -> Bool {
  (c is ('0'..<='9') && c.to_int() - 48 < radix) ||
  (radix == 16 && c is ('A'..<='F' | 'a'..<='f'))
}

///|
fn sign_end(line : String, pos : Int32) -> Int32 {
  if line.get(pos) is Some('+' | '-') {
    pos + 1
  } else {
    pos
  }
}

///|
fn component(line : String, at : Int32, radix : Int32) -> Int32? {
  let digits = @lexer.take_while(line, at, c => base_digit(c, radix))
  let hashes = @lexer.take_while(line, digits, c => c == '#')
  if digits > at && line.get(hashes) == Some('/') {
    let denom = @lexer.take_while(line, hashes + 1, c => base_digit(c, radix))
    guard denom > hashes + 1 else { return None }
    return Some(@lexer.take_while(line, denom, c => c == '#'))
  }
  if radix != 10 {
    return if digits > at { Some(hashes) } else { None }
  }
  let mut end = hashes
  if line.get(hashes) == Some('.') {
    let fractional = if digits == hashes {
      @lexer.take_while(line, hashes + 1, c => base_digit(c, 10))
    } else {
      hashes + 1
    }
    if digits == at && (hashes != digits || fractional == hashes + 1) {
      return None
    }
    end = @lexer.take_while(line, fractional, c => c == '#')
  } else if digits == at {
    return None
  }
  if line.get(end)
    is Some('e' | 's' | 'f' | 'd' | 'l' | 'E' | 'S' | 'F' | 'D' | 'L') {
    let start = sign_end(line, end + 1)
    end = @lexer.take_while(line, start, c => base_digit(c, 10))
    if end == start {
      return None
    }
  }
  Some(end)
}

///|
fn number_end(line : String, pos : Int32, radix : Int32) -> Int32? {
  let start = sign_end(line, pos)
  let signed = start != pos
  let end = if signed && line.get(start) is Some('i' | 'I') {
    start + 1
  } else {
    guard component(line, start, radix) is Some(after) else { return None }
    match line.get(after) {
      Some('i' | 'I') if signed => after + 1
      Some('@') => {
        guard component(line, sign_end(line, after + 1), radix) is Some(rhs) else {
          return None
        }
        rhs
      }
      Some('+' | '-') => {
        let imaginary = component(line, after + 1, radix).unwrap_or(after + 1)
        guard line.get(imaginary) is Some('i' | 'I') else { return None }
        imaginary + 1
      }
      _ if signed && radix == 10 => return None
      _ => after
    }
  }
  match line.get(end) {
    None | Some('(' | ')' | ';' | '"') => Some(end)
    Some(c) if @tokenizer.is_space(c) => Some(end)
    _ => None
  }
}
