///|
priv enum Part {
  Html
  Comment
  Script
}

///|
priv enum Mark {
  OpenComment
  CloseComment
  OpenScript
  CloseScript
}

///|
priv enum Step {
  Enter(Part, Mark)
  Leave(Mark)
  Read(Int32?)
}

///|
/// Comment openers take precedence when both delimiters start at the same
/// offset. The active child sees input only through its next delimiter.
fn route(part : Part, pos : Int32, find : (Mark) -> Int32?) -> Step {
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
fn Mark::style(self : Mark) -> String? {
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
priv struct Marks[T] {
  open_comment : T
  close_comment : T
  open_script : T
  close_script : T
}

///|
fn[T] Marks::get(self : Marks[T], mark : Mark) -> T {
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
pub struct State {
  priv html : @htmlmixed.State
  priv start_script : (Int32) -> Child
  priv marks : Marks[String]
  priv mut part : Part
  priv mut inner : Child?
}

///|
/// Start an HTML document with embedded script regions. The EJS, ERB, JSP
/// and ASPX MIME presets select JavaScript, Ruby, Java and C# respectively.
/// The optional standalone delimiters are nonempty literal strings.
pub fn State::new(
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
      let start = @javascript.State::factory(indent_unit=unit)
      base => {
        let s = start(base)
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
/// A single raw callback using fragment-relative UTF-16 offsets. The outer
/// host may supply a token start before the current position.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let mut active : (Int32, Int32, (Int32, Int32) -> (Int32, String?))? = None
  let mut owner = self.inner
  (start, pos) => {
    if !physical_equal(owner, self.inner) {
      owner = self.inner
      active = None
    }
    let find = mark => {
      source.find_literal(self.marks.get(mark), pos.max(0).min(line.length()))
    }
    match route(self.part, pos, find) {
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
          Some(cache) if cache.1 == limit &&
            pos >= cache.0 &&
            (self.part is Script || start >= cache.0) => cache
          _ => {
            let from = if limit == line.length() {
              0
            } else {
              (if self.part is Script { pos } else { start.min(pos) })
              .max(0)
              .min(limit)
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
              None => self.html.raw_line_reader(fragment)
            }
            let cache = (from, limit, read)
            active = Some(cache)
            cache
          }
        }
        let (end, style) = read(start - origin, pos - origin)
        (origin + end, style)
      }
    }
  }
}

///|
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
  let read = self.raw_line_reader(@tokenizer.Line::new(line, tab_size~))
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
