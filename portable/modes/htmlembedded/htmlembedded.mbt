///|
/// Current template region.
pub(all) enum Part {
  Html
  Comment
  Script
}

///|
/// Delimiter to find or consume for a template transition.
pub(all) enum Mark {
  OpenComment
  CloseComment
  OpenScript
  CloseScript
}

///|
/// Action for a delimiter or a region of child-mode text.
pub(all) enum Step {
  Enter(Part, Mark)
  Leave(Mark)
  Read(Int32?)
}

///|
/// Comment openers take precedence when both delimiters start at the same
/// offset. The active child sees input only through its next delimiter.
pub fn route(part : Part, pos : Int32, find : (Mark) -> Int32?) -> Step {
  match part {
    Html => {
      let comment = find(OpenComment)
      if comment == Some(pos) {
        return Enter(Comment, OpenComment)
      }
      let script = find(OpenScript)
      if script == Some(pos) {
        return Enter(Script, OpenScript)
      }
      Read(
        match (comment, script) {
          (Some(a), Some(b)) => Some(a.min(b))
          (Some(_) as c, _) => c
          (_, s) => s
        },
      )
    }
    Comment | Script => {
      let mark = if part is Comment { CloseComment } else { CloseScript }
      let close = find(mark)
      if close == Some(pos) {
        Leave(mark)
      } else {
        Read(close)
      }
    }
  }
}

///|
/// Style of the delimiter itself.
pub fn Mark::style(self : Mark) -> String? {
  match self {
    OpenComment => Some("comment comment-open")
    CloseComment => Some("comment comment-close")
    _ => None
  }
}

///|
pub(all) enum Script {
  Plain
  JavaScript
  Ruby
  Java
  CSharp
}

///|
/// The four delimiters of an embedded script mode.
pub(all) struct Marks[T] {
  open_comment : T
  close_comment : T
  open_script : T
  close_script : T
}

///|
/// Select the delimiter associated with a transition.
pub fn[T] Marks::get(self : Marks[T], mark : Mark) -> T {
  match mark {
    OpenComment => self.open_comment
    CloseComment => self.close_comment
    OpenScript => self.open_script
    CloseScript => self.close_script
  }
}

///|
priv struct Child {
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?)
  indent : (String, String?) -> Int32?
}

///|
struct State {
  html : @htmlmixed.State
  start_script : (Int32) -> Child
  marks : Marks[String]
  mut part : Part
  mut inner : Child?
}

///|
/// Start an HTML document with embedded script regions. The EJS, ERB, JSP
/// and ASPX MIME presets select JavaScript, Ruby, Java and C# respectively.
/// The optional standalone delimiters are nonempty literal strings.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  script~ : Script = Plain,
  indent_unit~ : Int32 = 2,
  open~ : String = "<%",
  close~ : String = "%>",
  open_comment~ : String = "<%--",
  close_comment~ : String = "--%>",
) -> State {
  {
    html: @htmlmixed.State::new(indent_unit~),
    start_script: child_factory(script, indent_unit),
    marks: {
      open_script: if open.is_empty() {
        "<%"
      } else {
        open
      },
      close_script: if close.is_empty() {
        "%>"
      } else {
        close
      },
      open_comment: if open_comment.is_empty() {
        "<%--"
      } else {
        open_comment
      },
      close_comment: if close_comment.is_empty() {
        "--%>"
      } else {
        close_comment
      },
    },
    part: Html,
    inner: None,
  }
}

///|
fn child_factory(script : Script, unit : Int32) -> (Int32) -> Child {
  match script {
    Plain =>
      _ => {
        read: line => (_, _) => (line.text.length(), None),
        indent: (_, _) => None,
      }
    Ruby =>
      _ => {
        let s = @ruby.State::new(indent_unit=unit)
        {
          read: line => s.raw_line_reader(line),
          indent: (text, _) => s.indent(text),
        }
      }
    JavaScript => {
      let template = @javascript.State::new(indent_unit=unit)
      base => {
        let s = template.fresh(base~)
        {
          read: line => s.raw_line_reader(line),
          indent: (text, _) => s.indentation(text),
        }
      }
    }
    Java | CSharp => {
      let dialect : @clike.Dialect = if script is Java { Java } else { CSharp }
      base => {
        let s = @clike.State::new(dialect~, indent_unit=unit, base~)
        {
          read: line => s.raw_line_reader(line),
          indent: (text, _) => s.indent_hint(text),
        }
      }
    }
  }
}

///|
pub fn State::indent(
  self : State,
  text : String,
  full_line? : String,
) -> Int32? {
  match (self.part, self.inner) {
    (Html, _) => self.html.indent(text, full_line?)
    (Script, Some(child)) => (child.indent)(text, full_line)
    _ => None
  }
}

///|
// A template transition can jump over many overlapping occurrences of a
// user-defined marker. Remember only the next match needed by this reader.
fn marker_search(line : String, needle : String) -> (Int32) -> Int32? {
  let mut origin = -1
  let mut next = None
  pos => {
    let from = pos.clamp(min=0, max=line.length())
    if origin < 0 || from < origin || (next is Some(hit) && from > hit) {
      origin = from
      next = line
        .unsafe_view(start=from, end=line.length())
        .find(needle[:])
        .map(i => from + i)
    }
    next
  }
}

///|
/// A single raw callback using fragment-relative UTF-16 offsets. The outer
/// host may supply a token start before the current position. Indentation uses
/// the supplied start’s physical column, including after a host rewinds it.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, raw=true)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  raw~ : Bool,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let markers : Marks[(Int32) -> Int32?] = {
    open_comment: marker_search(line, self.marks.open_comment),
    close_comment: marker_search(line, self.marks.close_comment),
    open_script: marker_search(line, self.marks.open_script),
    close_script: marker_search(line, self.marks.close_script),
  }
  let mut active : (Int32, Int32, (Int32, Int32) -> (Int32, String?))? = None
  let mut owner = self.inner
  (start, pos) => {
    if !physical_equal(owner, self.inner) {
      owner = self.inner
      active = None
    }
    match route(self.part, pos, mark => markers.get(mark)(pos)) {
      Enter(part, mark) => {
        self.part = part
        self.inner = if part is Script {
          Some((self.start_script)(self.html.indent("").unwrap_or(0)))
        } else {
          None
        }
        active = None
        (pos + self.marks.get(mark).length(), mark.style())
      }
      Leave(mark) => {
        self.part = Html
        self.inner = None
        active = None
        (pos + self.marks.get(mark).length(), mark.style())
      }
      Read(cut) => {
        let limit = cut.unwrap_or(line.length())
        if self.part is Comment {
          return (limit, Some("comment"))
        }
        let (origin, _, read) = match active {
          Some(cache) if cache.1 == limit && pos >= cache.0 => cache
          _ => {
            let from = if limit == line.length() {
              0
            } else {
              pos.max(0).min(limit)
            }
            let from = if line.get(from) is Some(c) && c.is_trailing_surrogate() {
              (from - 1).max(0)
            } else {
              from
            }
            let fragment = if from == 0 && limit == line.length() {
              source
            } else {
              source.segment(from, limit)
            }
            let read = match self.inner {
              Some(s) => (s.read)(fragment)
              None if raw => self.html.raw_line_reader(fragment)
              None => {
                let read = self.html.line_reader(fragment)
                (_, pos) => read(pos)
              }
            }
            let cache = (from, limit, read)
            active = Some(cache)
            cache
          }
        }
        let relative_start = start.max(@int.MIN_VALUE + origin) - origin
        let (end, style) = read(relative_start, pos - origin)
        (origin + end, style)
      }
    }
  }
}

///|
/// Highlight a line, treating HTML script elements like standalone HTMLMixed.
/// Its JavaScript lookahead ends at the closing tag. A raw reader instead
/// preserves the editor callback's view through the rest of the visible line.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    match self.part {
      Html => {
        if self.marks.open_comment == "\n" {
          self.part = Comment
        }
        if self.marks.open_script == "\n" {
          self.part = Script
          self.inner = Some(
            (self.start_script)(self.html.indent("").unwrap_or(0)),
          )
        }
      }
      Comment | Script => {
        let close = if self.part is Comment {
          self.marks.close_comment
        } else {
          self.marks.close_script
        }
        if close == "\n" {
          self.part = Html
          self.inner = None
        }
      }
    }
    return []
  }
  let read = self.reader(@tokenizer.Line::new(line, tab_size~), raw=false)
  @lexer.spans_from_code_units(line, pos => {
    for _ in 0..<10 {
      let result = read(pos, pos)
      if result.0 != pos {
        break result
      }
    } nobreak {
      abort("HTML embedded mode did not advance")
    }
  })
}

///|
pub fn tokenize(
  text : String,
  script~ : Script = Plain,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new(script~)
  @tokenizer.lines(text).map(l => s.tokenize_line(l, tab_size~)).collect()
}
