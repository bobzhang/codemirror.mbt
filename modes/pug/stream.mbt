///|
priv struct Stream[T] {
  text : () -> String
  mut start : Int32
  mut pos : Int32
  origin : () -> Int32
  indentation : () -> Int32
  hidden : (Int32) -> Int32
  child : (T, Stream[T], Int32?) -> String?
}

///|
fn unit(text : String, at : Int32) -> UInt16? {
  if at < 0 || at >= text.length() {
    None
  } else {
    Some(text[at])
  }
}

///|
fn[T] Stream::sol(self : Stream[T]) -> Bool {
  self.pos == (self.origin)()
}

///|
fn[T] Stream::eol(self : Stream[T]) -> Bool {
  self.pos >= (self.text)().length()
}

///|
fn[T] Stream::peek(self : Stream[T]) -> UInt16? {
  unit((self.text)(), self.pos)
}

///|
fn[T] Stream::advance(self : Stream[T]) -> Bool {
  guard !self.eol() else { return false }
  self.pos += 1
  true
}

///|
fn[T] Stream::eat(self : Stream[T], ch : UInt16) -> Bool {
  self.peek() == Some(ch) && self.advance()
}

///|
fn[T] Stream::current_view(self : Stream[T]) -> StringView {
  @lexer.token_view((self.text)()[:], self.start, self.pos)
}

///|
fn[T] Stream::current_width(self : Stream[T]) -> Int32 {
  self.current_view().length()
}

///|
fn[T] Stream::current(self : Stream[T]) -> String {
  @lexer.token_text((self.text)()[:], self.start, self.pos)
}

///|
fn[T] Stream::skip_to_end(self : Stream[T]) -> Unit {
  self.pos = (self.text)().length()
}

///|
fn[T] Stream::eat_space(self : Stream[T]) -> Bool {
  let start = self.pos
  if start >= 0 && start < (self.text)().length() {
    self.pos = @tokenizer.whitespace_end((self.text)(), start)
  }
  self.pos > start
}

///|
fn slice_offset(text : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (text.length() + pos).max(0)
  } else {
    pos.min(text.length())
  }
}

///|
fn at(text : String, pos : Int32, pattern : String) -> Bool {
  pos >= 0 &&
  pos <= text.length() - pattern.length() &&
  text.unsafe_range_equal(
    start=pos,
    pattern,
    other_start=0,
    len=pattern.length(),
  )
}

///|
fn[T] Stream::match_str(
  self : Stream[T],
  s : String,
  consume~ : Bool = true,
) -> Bool {
  let text = (self.text)()
  let first = slice_offset(text, self.pos)
  guard self.pos <= 0x7fffffff - s.length() &&
    slice_offset(text, self.pos + s.length()) - first == s.length() &&
    at(text, first, s) else {
    return false
  }
  if consume {
    self.pos += s.length()
  }
  true
}

///|
priv enum Rule {
  Call
  NamedArgs
  In
  FilterName
  Code
  Id
  ClassName
  AttrName
  Attributes
  Comment
  Colon
  Text
  Html
}

///|
fn keyword_end(text : String, i : Int32, word : String) -> Int32 {
  let end = i + word.length()
  if at(text, i, word) && !(unit(text, end) is Some(c) && @lexer.ascii_word(c)) {
    end
  } else {
    i
  }
}

///|
fn name_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn tag_end(text : String, word_end : Int32) -> Int32 {
  let mut end = word_end
  for j = word_end; j < text.length(); j = j + 1 {
    match text[j] {
      '-' | ':' => ()
      c if @lexer.ascii_word(c) => end = j + 1
      _ => break
    }
  }
  end
}

///|
fn spaces(text : String, i : Int32) -> Int32 {
  @lexer.take_while(text, i, c => c == ' ')
}

///|
fn line_end(text : String, i : Int32) -> Int32 {
  @lexer.take_while(text, i, c => c != '\n')
}

///|
fn match_rule(rule : Rule, text : String, i : Int32) -> Int32 {
  match rule {
    In => keyword_end(text, i, " in")
    Attributes => keyword_end(text, i, "&attributes")
    Call | FilterName | Id | ClassName => {
      let ch : UInt16 = match rule {
        Call => '+'
        FilterName => ':'
        Id => '#'
        _ => '.'
      }
      guard unit(text, i) == Some(ch) else { return i }
      let end = @lexer.take_while(text, i + 1, name_unit)
      if end > i + 1 {
        end
      } else {
        i
      }
    }
    NamedArgs => {
      guard unit(text, i) == Some('(') else { return i }
      lexmatch text[i:] with longest {
        (re"^\( *[a-zA-Z0-9_\-]+ *=" as args, after=_) => i + args.length()
        _ => i
      }
    }
    Code =>
      if at(text, i, "!=") {
        i + 2
      } else if unit(text, i) is Some('=' | '-') {
        i + 1
      } else {
        i
      }
    AttrName => @lexer.take_while(text, i, c => !(c is ('=' | ',' | ')' | '!')))
    Comment => {
      let first = spaces(text, i)
      if at(text, first, "//") {
        line_end(text, first + 2)
      } else {
        i
      }
    }
    Colon => if unit(text, i) == Some(':') { spaces(text, i + 1) } else { i }
    Text => {
      guard unit(text, i) is Some('|' | ' ') else { return i }
      let end = line_end(text, i + 1)
      if end > i + 1 {
        end
      } else {
        i
      }
    }
    Html => if unit(text, i) == Some('<') { line_end(text, i + 1) } else { i }
  }
}

///|
fn[T] Stream::matches(
  self : Stream[T],
  rule : Rule,
  consume~ : Bool = true,
) -> Bool {
  let text = (self.text)()
  let first = slice_offset(text, self.pos)
  let end = match_rule(rule, text, first)
  guard end > first else { return false }
  if consume {
    self.pos += end - first
  }
  true
}
