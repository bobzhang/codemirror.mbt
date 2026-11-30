// Line lookup utilities.

///|
/// Find the line object corresponding to the given line number.
pub fn get_line(doc : Doc, n : Int32) -> Line {
  let mut n = n - doc.first
  if n < 0 || n >= doc.size() {
    abort(
      "There is no line " + (n + doc.first).to_string() + " in the document.",
    )
  }
  let mut chunk = doc.root
  while !chunk.is_leaf {
    for child in chunk.children {
      let sz = child.chunk_size()
      if n < sz {
        chunk = child
        break
      }
      n -= sz
    }
  }
  chunk.lines[n]
}

///|
/// Get the part of a document between two positions, as an array of
/// strings.
pub fn get_between(doc : Doc, start : Pos, end : Pos) -> Array[String] {
  let out = []
  let mut n = start.line
  doc.iter_range(start.line, end.line + 1, line => {
    let mut text = line.text
    if n == end.line {
      text = slice(text, 0, end=end.ch)
    }
    if n == start.line {
      text = slice(text, start.ch)
    }
    out.push(text)
    n += 1
    false
  })
  out
}

///|
/// Get the lines between from and to, as array of strings.
pub fn get_lines(doc : Doc, from : Int32, to : Int32) -> Array[String] {
  let out = []
  doc.iter_range(from, to, line => {
    out.push(line.text)
    false
  })
  out
}

///|
/// Update the height of a line, propagating the change upwards.
pub fn update_line_height(line : Line, height : Double) -> Unit {
  let diff = height - line.height
  if diff != 0.0 {
    line.height += diff
    let mut n = line.parent
    while n is Some(c) {
      c.height += diff
      n = c.parent
    }
  }
}

///|
fn refresh_detached_line_height(doc : Doc, line : Line) -> Unit {
  update_line_height(line, if line_is_hidden(doc, line) { 0.0 } else { 1.0 })
}

///|
/// Find a line's number by walking up through its parent links. Returns
/// None when the line is no longer in a document.
pub fn line_no(line : Line) -> Int32? {
  guard line.parent is Some(cur) else { return None }
  let mut cur = cur
  let mut no = index_of_phys(cur.lines, line)
  while cur.parent is Some(chunk) {
    for c in chunk.children {
      if physical_equal(c, cur) {
        break
      }
      no += c.chunk_size()
    }
    cur = chunk
  }
  match cur.owner {
    Some(doc) => Some(no + doc.first)
    None => Some(no)
  }
}

///|
fn line_no_(line : Line) -> Int32 {
  line_no(line).unwrap_or(0)
}

///|
/// Find the line at the given vertical position.
pub fn line_at_height(doc : Doc, h : Double) -> Int32 {
  let mut n = doc.first
  let mut chunk = doc.root
  let mut h = h
  while !chunk.is_leaf {
    let mut descended = false
    for child in chunk.children {
      let ch = child.height
      if h < ch {
        chunk = child
        descended = true
        break
      }
      h -= ch
      n += child.chunk_size()
    }
    if !descended {
      return n
    }
  }
  let mut i = 0
  while i < chunk.lines.length() {
    let lh = chunk.lines[i].height
    if h < lh {
      break
    }
    h -= lh
    i += 1
  }
  n + i
}

///|
pub fn is_line(doc : Doc, l : Int32) -> Bool {
  l >= doc.first && l < doc.first + doc.size()
}

///|
fn line_number_for(options : Options, i : Int32) -> String {
  (options.line_number_formatter)(i + options.first_line_number)
}
