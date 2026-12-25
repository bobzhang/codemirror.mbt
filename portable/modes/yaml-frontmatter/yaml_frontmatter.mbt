// Markdown (or another base mode) with an optional YAML front matter (port
// of mode/yaml-frontmatter/yaml-frontmatter.js).

///|
priv enum Section {
  Start
  Frontmatter
  Body
}

///|
struct Routing[Y] {
  mut section : Section
  mut yaml : Y?
}

///|
fn index_at(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn triple(line : String, start : Int32, c : UInt16) -> Bool {
  line.get(start) == Some(c) &&
  line.get(start + 1) == Some(c) &&
  line.get(start + 2) == Some(c)
}

///|
pub fn[Y, R] Routing::read(
  self : Routing[Y],
  line : String,
  pos : Int32,
  sol : Bool,
  start_yaml : () -> Y,
  read_yaml : (Y) -> R,
  read_body : () -> R,
) -> R {
  match self.section {
    Start => {
      let from = index_at(line, pos)
      if triple(line, from, '-') {
        self.section = Frontmatter
        let yaml = start_yaml()
        self.yaml = Some(yaml)
        read_yaml(yaml)
      } else {
        self.section = Body
        read_body()
      }
    }
    Frontmatter => {
      let from = index_at(line, pos)
      let close = sol && (triple(line, from, '-') || triple(line, from, '.'))
      let token = read_yaml(self.yaml.unwrap())
      if close {
        self.section = Body
        self.yaml = None
      }
      token
    }
    Body => read_body()
  }
}

///|
/// A stateful body highlighter, with physical-line lookahead for SETEXT headings.
struct BodyMode {
  read : (@tokenizer.Line, String?) -> (Int32, Int32) -> (Int32, String?)
  blank : (Int32) -> Unit
  indent : (String, String?) -> Int32?
}

///|
#alias(new, pending_deprecated="Use `BodyMode(...)` instead")
pub fn BodyMode::BodyMode(
  read : (@tokenizer.Line, String?) -> (Int32, Int32) -> (Int32, String?),
  blank~ : (Int32) -> Unit = _ => (),
  indent~ : (String, String?) -> Int32? = (_, _) => None,
) -> BodyMode {
  { read, blank, indent, }
}

///|
struct State {
  routing : Routing[@yaml.State]
  body : BodyMode
}

///|
/// A document starts in GFM unless its first token opens a YAML header.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(body? : BodyMode, indent_unit~ : Int32 = 2) -> State {
  let body = body.unwrap_or_else(() => {
    let gfm = @gfm.State::new(indent_unit~)
    BodyMode::new(
      (source, next) => gfm.raw_line_reader(source, next_line?=next),
      blank=tab_size => ignore(gfm.tokenize_line("", tab_size~)),
      indent=(after, line) => gfm.indent(after, full_line?=line),
    )
  })
  { routing: Routing::new(), body, }
}

///|
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  match self.routing.section {
    Frontmatter => None
    _ => (self.body.indent)(after, full_line)
  }
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  next_line? : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    if !(self.routing.section is Frontmatter) {
      (self.body.blank)(tab_size)
    }
    return []
  }
  let source = @tokenizer.Line::new(line, tab_size~)
  let mut yaml_read : ((Int32, Int32) -> (Int32, String?))? = None
  let mut body_read : ((Int32, Int32) -> (Int32, String?))? = None
  @lexer.spans_from_raw_tokens(line, (start, pos) => {
    self.routing.read(
      line,
      pos,
      pos == 0,
      @yaml.State::new,
      yaml => {
        let read = yaml_read.unwrap_or_else(() => {
          let read = yaml.raw_line_reader(source)
          yaml_read = Some(read)
          read
        })
        read(start, pos)
      },
      () => {
        let read = body_read.unwrap_or_else(() => {
          let read = (self.body.read)(source, next_line)
          body_read = Some(read)
          read
        })
        read(start, pos)
      },
    )
  })
}

///|
pub fn tokenize(
  text : String,
  body? : BodyMode,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(body?)
  let lines = @tokenizer.lines(text).collect()
  lines.mapi((i, line) => {
    state.tokenize_line(line, next_line?=lines.get(i + 1), tab_size~)
  })
}

///|
#alias(new, pending_deprecated="Use `Routing(...)` instead")
pub fn[Y] Routing::Routing() -> Routing[Y] {
  { section: Start, yaml: None, }
}

///|
pub fn[Y] Routing::copy(self : Routing[Y], copy_yaml : (Y) -> Y) -> Routing[Y] {
  { ..self, yaml: self.yaml.map(copy_yaml), }
}

///|
pub fn[Y] Routing::active_yaml(self : Routing[Y]) -> Y? {
  match self.section {
    Frontmatter => self.yaml
    _ => None
  }
}
