///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  // A predicate/object pattern has no closing punctuation.
  closer : UInt16?
  mut align : Bool?
}

///|
struct Layout {
  indent_unit : Int32
  cur_punc : Ref[UInt16?]
  close_parent_pattern : Bool
  mut context : Ctx?
  mut indent : Int32
}

///|
fn Layout::push_context(self : Layout, closer : UInt16?, col : Int32) -> Unit {
  self.context = Some({
    prev: self.context,
    indent: self.indent,
    col,
    closer,
    align: None,
  })
}

///|
fn Layout::pop_context(self : Layout) -> Unit {
  match self.context {
    Some(c) => {
      self.indent = c.indent
      self.context = c.prev
    }
    None => ()
  }
}

///|
fn Layout::in_pattern(self : Layout) -> Bool {
  self.context is Some(c) && c.closer is None
}

///|
#alias(new, pending_deprecated="Use `Layout(...)` instead")
pub fn Layout::Layout(
  indent_unit : Int32,
  close_parent_pattern~ : Bool,
) -> Layout {
  {
    indent_unit,
    close_parent_pattern,
    cur_punc: Ref(None),
    context: None,
    indent: 0,
  }
}

///|
/// Each editor state has its own root and shares existing context nodes
/// and the dialect's last punctuation, as in the original RDF modes.
pub fn Layout::copy(self : Layout) -> Layout {
  { ..self, }
}

///|
pub fn Layout::token(
  self : Layout,
  stream : @mode.StringStream,
  base : Bool,
  read : (String, Int32, Int32) -> (Int32, String?),
) -> String? {
  if stream.sol() {
    match self.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
    self.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let pos = stream.pos
  let (end, style) = read(stream.string, pos, stream.start)
  stream.pos = end
  if base {
    let c = stream.string.get(pos)
    self.cur_punc.val = if c is Some(u) && punctuation(u) { c } else { None }
  }
  if style != Some("comment") {
    match self.context {
      Some(c) if c.align is None && c.closer is Some(_) => c.align = Some(true)
      _ => ()
    }
  }
  match self.cur_punc.val {
    Some('(') => self.push_context(Some(')'), stream.column())
    Some('[') => self.push_context(Some(']'), stream.column())
    Some('{') => self.push_context(Some('}'), stream.column())
    Some(']' | '}' | ')' as p) => {
      while self.in_pattern() {
        self.pop_context()
      }
      match self.context {
        Some(c) if c.closer == Some(p) => {
          self.pop_context()
          if self.close_parent_pattern && p == '}' && self.in_pattern() {
            self.pop_context()
          }
        }
        _ => ()
      }
    }
    Some('.') if self.in_pattern() => self.pop_context()
    _ =>
      if style
        is Some("atom" | "string" | "variable" | "variable-2" | "variable-3") {
        match self.context {
          Some(c) =>
            if c.closer is Some('}' | ']') {
              self.push_context(None, stream.column())
            } else if c.closer is None && c.align != Some(true) {
              c.align = Some(true)
              c.col = stream.column()
            }
          None => ()
        }
      }
  }
  style
}

///|
pub fn Layout::indent(self : Layout, text_after : String) -> Int32 {
  let first_char = text_after.get(0)
  let mut context = self.context
  if first_char is Some(']' | '}') {
    while context is Some(c) && c.closer is None {
      context = c.prev
    }
  }
  match context {
    None => 0
    Some(c) => {
      let closing = c.closer is Some(ch) && first_char == Some(ch)
      if c.closer is None {
        c.col
      } else if c.align == Some(true) {
        c.col + (if closing { 0 } else { 1 })
      } else {
        c.indent + (if closing { 0 } else { self.indent_unit })
      }
    }
  }
}
