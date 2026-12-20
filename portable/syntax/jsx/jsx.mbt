///|
/// JSX, or TSX with `typescript`, as a `Mode[State]`.
///
/// JSX embeds JavaScript and JavaScript embeds JSX, mid-line both ways, so
/// the state is a stack of layers. A JavaScript layer holds the JavaScript
/// mode's own state. Where that mode finds a `<` that may start an
/// expression, it stops, and an element layer goes on top until the
/// element closes. A `{` in an element starts a fresh JavaScript layer,
/// which stops at its matching `}`.
///
/// The host reads where JavaScript stops from `@javascript.run`, so it
/// composes the typed JavaScript state rather than an erased
/// `TokenizerState` through `TokenSink::embed`: an erased tokenizer cannot
/// say where on the line it stopped.
pub fn mode(typescript~ : Bool = false) -> @syntax.Mode[State] {
  let dialect : @javascript.Dialect = if typescript {
    TypeScript
  } else {
    JavaScript
  }
  @syntax.Mode::new(
    if typescript {
      "tsx"
    } else {
      "jsx"
    },
    initial={ layers: @list.List([Script(@javascript.initial)]), },
    tokenize_line=(line, state, sink) => {
      let lexer = Lexer::{ dialect, line, sink, layers: state.layers, pos: 0, }
      lexer.run()
    },
  ).with_folding([
    Brackets("{}[]"),
    BlockComments("/*", "*/", nested=false),
    LineComments("//", docs=None),
    Regions(prefix="//", start="#region", end="#endregion"),
  ])
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// The open layers, innermost first. The last is always JavaScript.
  layers : @list.List[Layer]
}

///|
#derive(Eq, Hash, Debug)
priv enum Layer {
  /// JavaScript, in its own state.
  Script(@javascript.State)
  /// Inside a tag's `<...>`: `closing` for `</...>`, `named` once the tag
  /// name is read, `depth` elements open around it, and the quote of an
  /// attribute string still open at a line end, or 0.
  Tag(closing~ : Bool, named~ : Bool, depth~ : Int32, quote~ : UInt16)
  /// Between tags, inside `depth` open elements.
  Children(depth~ : Int32)
}

///|
/// Tag names and the brackets around them.
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
/// A character reference such as `&amp;`.
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
priv struct Lexer {
  dialect : @javascript.Dialect
  line : StringView
  sink : @syntax.TokenSink
  mut layers : @list.List[Layer]
  mut pos : Int32
}

///|
fn Lexer::replace(self : Lexer, layer : Layer) -> Unit {
  if self.layers is More(_, tail~) {
    self.layers = tail.prepend(layer)
  }
}

///|
fn Lexer::push(self : Lexer, layer : Layer) -> Unit {
  self.layers = self.layers.prepend(layer)
}

///|
fn Lexer::emit(self : Lexer, end : Int32, tag : @syntax.Tag) -> Unit {
  self.sink.push(self.pos, end, tag)
  self.pos = end
}

///|
/// The outermost element closed: back to the JavaScript around it.
fn Lexer::close_element(self : Lexer) -> Unit {
  if self.layers is More(_, tail=More(Script(state), tail~)) {
    self.layers = tail.prepend(Script(state.after_element()))
  }
}

///|
fn is_name_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$' | '-' | '.' | ':') ||
  c >= 0x80
}

///|
/// TSX type arguments after a tag name, `<Table<Row>`, on one line.
fn Lexer::type_arguments(self : Lexer) -> Unit {
  let line = self.line
  let n = line.length()
  let mut depth = 0
  while self.pos < n {
    let at = self.pos
    match line[at] {
      '<' => {
        depth += 1
        self.emit(at + 1, operator)
      }
      '>' => {
        depth -= 1
        self.emit(at + 1, operator)
        if depth == 0 {
          return
        }
      }
      '|' | '&' => self.emit(at + 1, operator)
      ',' | '[' | ']' | '.' => self.emit(at + 1, punctuation)
      c if is_name_char(c) && c != '-' => {
        let mut end = at + 1
        while end < n && is_name_char(line[end]) && line[end] != '-' {
          end += 1
        }
        self.emit(end, type_)
      }
      _ => self.pos += 1
    }
  }
}

///|
fn Lexer::run(self : Lexer) -> State {
  let line = self.line
  let n = line.length()
  while self.layers is More(layer, ..) {
    match layer {
      Script(state) => {
        let (next, stop) = @javascript.run(
          self.dialect,
          line,
          self.pos,
          state,
          self.sink,
          jsx=true,
        )
        self.replace(Script(next))
        match stop {
          End => break
          Element(at) => {
            self.pos = at
            self.emit(at + 1, tag)
            self.push(Tag(closing=false, named=false, depth=0, quote=0))
          }
          Hole(at) => {
            self.pos = at
            self.emit(at + 1, punctuation)
            if self.layers is More(_, tail~) {
              self.layers = tail
            }
          }
        }
      }
      Tag(closing~, named~, depth~, quote~) => {
        guard self.pos < n else { break }
        if quote != 0 {
          // An attribute string continued from the line before.
          let mut end = self.pos
          while end < n && line[end] != quote {
            end += 1
          }
          if end < n {
            self.emit(end + 1, string)
            self.replace(Tag(closing~, named~, depth~, quote=0))
          } else {
            self.emit(n, string)
          }
          continue
        }
        let at = self.pos
        let c = line[at]
        match c {
          ' ' | '\t' => self.pos += 1
          '>' => {
            self.emit(at + 1, tag)
            if !closing {
              self.replace(Children(depth=depth + 1))
            } else if depth > 1 {
              self.replace(Children(depth=depth - 1))
            } else {
              self.close_element()
            }
          }
          '/' if line.get(at + 1) == Some('>') => {
            self.emit(at + 2, tag)
            if depth > 0 {
              self.replace(Children(depth~))
            } else {
              self.close_element()
            }
          }
          '"' | '\'' => {
            let mut end = at + 1
            while end < n && line[end] != c {
              end += 1
            }
            if end < n {
              self.emit(end + 1, string)
            } else {
              // JSX attribute strings may span lines.
              self.emit(n, string)
              self.replace(Tag(closing~, named~, depth~, quote=c))
            }
          }
          '<' if named && self.dialect is TypeScript => self.type_arguments()
          '{' => {
            self.emit(at + 1, punctuation)
            self.push(Script(@javascript.hole))
          }
          '=' => self.emit(at + 1, punctuation)
          _ if is_name_char(c) => {
            let mut end = at + 1
            while end < n && is_name_char(line[end]) {
              end += 1
            }
            self.emit(end, if named { attribute } else { tag })
            self.replace(Tag(closing~, named=true, depth~, quote=0))
          }
          _ => self.pos += 1
        }
      }
      Children(depth~) => {
        guard self.pos < n else { break }
        let at = self.pos
        match line[at] {
          '<' if line.get(at + 1) == Some('/') => {
            self.emit(at + 2, tag)
            self.replace(Tag(closing=true, named=false, depth~, quote=0))
          }
          '<' => {
            self.emit(at + 1, tag)
            self.replace(Tag(closing=false, named=false, depth~, quote=0))
          }
          '{' => {
            self.emit(at + 1, punctuation)
            self.push(Script(@javascript.hole))
          }
          '&' => {
            let mut end = at + 1
            while end < n &&
                  end - at < 32 &&
                  (is_name_char(line[end]) || line[end] == '#') {
              end += 1
            }
            if end < n && line[end] == ';' && end > at + 1 {
              self.emit(end + 1, escape)
            } else {
              self.pos += 1
            }
          }
          _ => {
            let mut end = at + 1
            while end < n && !(line[end] is ('<' | '{' | '&')) {
              end += 1
            }
            self.pos = end
          }
        }
      }
    }
  }
  { layers: self.layers, }
}
