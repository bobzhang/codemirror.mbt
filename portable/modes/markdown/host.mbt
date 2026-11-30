///|
/// Drive the Markdown parser with child states supplied by a host editor.
pub struct HostState[T] {
  priv engine : MdState[T]
  priv mut lookahead : Lookahead?
}

///|
/// Build independent states using the same HTML and fenced-language configuration.
pub fn[T] host_mode(
  options : Map[String, Json],
  start_html : () -> T,
  start_fence : (String) -> T?,
  html_ended : (T) -> Bool,
  html_missing : Bool,
) -> () -> HostState[T] {
  let conf = Conf::new(
    options, start_html, start_fence, html_ended, html_missing,
  )
  () => { engine: MdState::new(conf), lookahead: None, }
}

///|
// A detached stream resets Markdown's paragraph state, but identical visible
// text retains its regex projection and other immutable line facts.
fn[T] HostState::line_lookahead(
  self : HostState[T],
  line : String,
) -> Lookahead {
  match self.lookahead {
    Some(saved) if saved.line.length() == line.length() &&
      physical_equal(saved.line.data(), line) => saved
    _ => {
      let saved = Lookahead::new(line[:])
      self.lookahead = Some(saved)
      saved
    }
  }
}

///|
/// Apply one editor callback. The host may replace the visible line or move the cursor during child callbacks.
pub fn[T] HostState::read(
  self : HostState[T],
  line : () -> String,
  line_start : Int32,
  start : Int32,
  pos : Int32,
  same_stream : Bool,
  column : () -> Int32,
  next_line : () -> String?,
  delegate : (T, Int32, Int32) -> (Int32, Int32, String?),
) -> (Int32, Int32, String?) {
  let same_line = self.engine.this_line.is_blank is Some(_) && same_stream
  let cursor : Cursor[T] = {
    string: line()[:],
    host_line: Some(line),
    line_start,
    pos,
    start,
    visual_column: _ => column(),
    next_heading: () => next_heading(next_line()),
    lookahead: () => self.line_lookahead(line()),
    is_blank: () => {
      let text = line()
      @tokenizer.whitespace_end(text, 0) == text.length()
    },
    has_link_definition: () => link_definition(line()),
    delegate,
  }
  let style = self.engine.read(cursor, same_line)
  (cursor.start, cursor.pos, style)
}

///|
/// Copy child states using the host callback. Preserve shared line facts and reset the editor’s transient formatting flags.
pub fn[T] HostState::copy_for_editor(
  self : HostState[T],
  clone : (T) -> T,
) -> HostState[T] {
  { engine: self.engine.copy(clone), lookahead: None, }
}

///|
pub fn[T] HostState::active_child(self : HostState[T]) -> T? {
  self.engine.active_child()
}

///|
pub fn[T] HostState::property(self : HostState[T], key : String) -> Json {
  self.engine.property(key)
}

///|
pub fn[T] HostState::blank_line(self : HostState[T]) -> String? {
  blank_line(self.engine)
}

///|
fn[T] MdState::copy(self : MdState[T], clone : (T) -> T) -> MdState[T] {
  {
    ..self,
    html_state: self.html_state.map(clone),
    local_state: self.local_state.map(clone),
    formatting: None,
    list_stack: self.list_stack.copy(),
    // Not copied by the original (undefined in the copy).
    task_open: false,
    task_closed: false,
    image: false,
    image_alt_text: false,
    image_marker: false,
    // An editor copy skips recomputing this line's indentation delta.
    indentation_diff: Some(-1),
  }
}

///|
fn[T] MdState::property(self : MdState[T], key : String) -> Json {
  let b = x => Json::boolean(x)
  match key {
    "code" => Json::number(self.code.to_double())
    "header" => Json::number(self.header.to_double())
    "quote" => Json::number(self.quote.to_double())
    "em" =>
      match self.em {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "strong" =>
      match self.strong {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "linkText" => b(self.link_text)
    "linkHref" => b(self.link_href)
    "strikethrough" => b(self.strikethrough)
    "list" =>
      match self.list {
        No => b(false)
        Nul => Json::null()
        Yes => b(true)
      }
    "listStack" =>
      Json::array(self.list_stack.map(n => Json::number(n.to_double())))
    "indentation" => Json::number(self.indentation.to_double())
    "taskList" => b(self.task_list)
    "hr" => b(self.hr)
    _ => Json::null()
  }
}
