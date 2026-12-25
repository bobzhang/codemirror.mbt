///|
/// Standalone counterpart of a single parseDelimiters multiplex region.
/// The base receives bounded fragments of a physical line. Each opener
/// starts fresh template state and its first callback sees the full line.
struct Template[T] {
  mut inner : T
  base : ((@tokenizer.Line) -> (Int32) -> (Int32, String?))?
  mut inside : Bool
}

///|
#alias(new, pending_deprecated="Use `Template(...)` instead")
pub fn[T] Template::Template(
  inner : T,
  base? : (@tokenizer.Line) -> (Int32) -> (Int32, String?),
) -> Template[T] {
  { inner, base, inside: false, }
}

///|
pub fn[T] Template::tokenize_line(
  self : Template[T],
  line : String,
  tab_size~ : Int32,
  find_open~ : (String, Int32) -> Int32,
  find_close~ : (String, Int32) -> (Int32, Int32),
  new_inner~ : () -> T,
  read_inner~ : (T, StringView, Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  guard self.base is Some(base) else {
    return spans_from_code_units(line, pos => {
      read_inner(self.inner, line[:], pos)
    })
  }
  let source = @tokenizer.Line::new(line, tab_size~)
  if line.is_empty() {
    // The active base still receives the physical blank line, even though
    // there is no token to request from its reader.
    if !self.inside {
      ignore(base(source))
    }
    return []
  }
  let mut outer : (Int32, (Int32) -> (Int32, String?))? = None
  let mut closing : (Int32, Int32)? = None
  spans_from_code_units(line, pos => {
    if !self.inside {
      let (limit, read) = match outer {
        Some(pair) => pair
        None => {
          let bound = find_open(line, pos)
          let reader = if pos == 0 && bound == line.length() {
            base(source)
          } else if bound > pos {
            let read = base(source.segment(pos, bound))
            offset => {
              let (end, style) = read(offset - pos)
              (end + pos, style)
            }
          } else {
            offset => (offset, None)
          }
          let pair = (bound, reader)
          outer = Some(pair)
          pair
        }
      }
      if pos < limit {
        return read(pos)
      }
      self.inside = true
      self.inner = new_inner()
      outer = None
      closing = None
      // parseDelimiters lets the inner mode consume its complete opening.
      return read_inner(self.inner, line[:], pos)
    }
    let (begin, limit) = match closing {
      Some(pair) if pair.0 >= pos => pair
      _ => {
        let pair = find_close(line, pos)
        closing = Some(pair)
        pair
      }
    }
    let (end, style) = read_inner(
      self.inner,
      line.unsafe_view(start=0, end=limit),
      pos,
    )
    if begin < line.length() && end == limit {
      self.inside = false
    }
    (end, style)
  })
}
