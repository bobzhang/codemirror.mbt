// SPARQL name classes from CodeMirror's UTF-16 variable and prefixed-name rules.

///|
fn variable_start(c : UInt16) -> Bool {
  @lexer.ascii_word(c) ||
  c
  is (0xc0..<=0xd6
  | 0xd8..<=0xf6
  | 0xf8..<=0x2ff
  | 0x370..<=0x37d
  | 0x37f..<=0x1fff
  | 0x200c..<=0x200d
  | 0x2070..<=0x218f
  | 0x2c00..<=0x2fef
  | 0x3001..<=0xd7ff
  | 0xf900..<=0xfdcf
  | 0xfdf0..<=0xfffd)
}

///|
fn variable_part(c : UInt16) -> Bool {
  variable_start(c) || c is (0xb7 | 0x300..<=0x36f | 0x203f..<=0x2040)
}

///|
fn prefix_end(line : String, pos : Int32, failed_until : Ref[Int32]?) -> Int32? {
  // A standalone line is scanned in order. Every later letter in a failed
  // run has the same terminator, so its prefix lookahead is already settled.
  if failed_until is Some(cache) && pos <= cache.val {
    return None
  }
  let end = @lexer.take_while(line, pos, c => {
    @lexer.ascii_word(c) || c is ('-' | '.')
  })
  if line.get(end) == Some(':') && (end == pos || line[end - 1] != '.') {
    return Some(end + 1)
  }
  if failed_until is Some(cache) {
    cache.val = end
  }
  None
}

///|
fn hex(c : UInt16) -> Bool {
  c is ('a'..<='f' | 'A'..<='F' | '0'..<='9')
}

///|
fn local_end(line : String, from : Int32) -> Int32 {
  let mut end = from
  while end < line.length() {
    match line[end] {
      ':' | '-' => end += 1
      '.' if line.get(end + 1) is Some(c) &&
        (@lexer.ascii_word(c) || c is ('-' | '\\' | '%')) => end += 1
      '\\' if line.get(end + 1) is Some(c) &&
        "-\\_~.!$&'()*+,;=/?#@%".contains_code_unit(c) => end += 2
      '%' if line.get(end + 1) is Some(x) &&
        hex(x) &&
        line.get(end + 2) is Some(y) &&
        hex(y) => end += 3
      c if @lexer.ascii_word(c) => end += 1
      _ => break
    }
  }
  end
}
