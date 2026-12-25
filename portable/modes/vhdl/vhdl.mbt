///|
fn words(s : String) -> Set[String] {
  Set::from_iter(s.split(",").map(w => w.to_owned()))
}

///|
let keywords : Set[String] = words(
  "abs,access,after,alias,all,and,architecture,array,assert,attribute,begin,block," +
  "body,buffer,bus,case,component,configuration,constant,disconnect,downto,else,elsif,end,end block,end case," +
  "end component,end for,end generate,end if,end loop,end process,end record,end units,entity,exit,file,for," +
  "function,generate,generic,generic map,group,guarded,if,impure,in,inertial,inout,is,label,library,linkage," +
  "literal,loop,map,mod,nand,new,next,nor,null,of,on,open,or,others,out,package,package body,port,port map," +
  "postponed,procedure,process,pure,range,record,register,reject,rem,report,return,rol,ror,select,severity,signal," +
  "sla,sll,sra,srl,subtype,then,to,transport,type,unaffected,units,until,use,variable,wait,when,while,with,xnor,xor",
)

///|
let block_keywords : Set[String] = {
  let names : Set[String] = Set([])
  for
    word in "architecture,entity,begin,case,port,else,elsif,end,for,function,if".split(
      ",",
    ) {
    names.insert(word.to_owned())
    names.insert(word.to_upper().to_owned())
    names.insert(word[0:1].to_owned().to_upper() + word[1:].to_owned())
  }
  names
}

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
struct State {
  indent_unit : Int32
  multi_line_strings : Bool
  /// The open string's quote, if inside a string.
  mut string_quote : UInt16?
  mut context : Ctx
  mut indented : Int32
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  multi_line_strings~ : Bool = false,
) -> State {
  {
    indent_unit,
    multi_line_strings,
    string_quote: None,
    context: {
      indented: base - indent_unit,
      column: 0,
      type_: "top",
      align: Some(false),
      prev: None,
    },
    indented: 0,
  }
}

///|
fn word(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '$'
}

///|
fn punctuation(c : UInt16) -> Bool {
  c is ('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.')
}

///|
fn operator(c : UInt16) -> Bool {
  punctuation(c) ||
  c
  is ('&'
  | '|'
  | '~'
  | '>'
  | '<'
  | '!'
  | '*'
  | '#'
  | '%'
  | '@'
  | '+'
  | '/'
  | '='
  | '?'
  | '^'
  | '-')
}

///|
fn State::string(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?, String?) {
  let from = pos.max(0).min(line.length())
  if line.unsafe_view(start=from, end=line.length()).find_code_unit(quote)
    is Some(found) {
    self.string_quote = None
    return (
      from + found + 1,
      Some(if quote == '"' { "string-2" } else { "string" }),
      None,
    )
  }
  if !self.multi_line_strings {
    self.string_quote = None
  }
  (line.length(), Some(if quote == '"' { "string-2" } else { "string" }), None)
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn spelling(line : String, start : Int32, end : Int32) -> (String?, String?) {
  let lo = slice_index(line, start)
  let hi = slice_index(line, end)
  // All keywords are ASCII. Neither half of a split scalar can be part of one.
  if hi <= lo ||
    line[lo].is_trailing_surrogate() ||
    line[hi - 1].is_leading_surrogate() {
    return (Some("variable"), None)
  }
  let original = line[lo:hi].to_owned()
  // Kelvin sign is the only non-ASCII scalar whose JS lowercase is ASCII.
  let lower = if original.contains("K") {
    original.replace_all(old="K", new="k").to_lower()
  } else {
    original.to_lower()
  }
  if !keywords.contains(lower) {
    return (Some("variable"), None)
  }
  // Only these three spellings introduce a statement context in the reference.
  let statement = block_keywords.contains(original)
  (Some("keyword"), if statement { Some("newstatement") } else { None })
}

///|
fn State::lex(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?, String?) {
  if self.string_quote is Some(q) {
    return self.string(line, pos, q)
  }
  let c = line.get(pos)
  let from = if pos < line.length() { pos + 1 } else { pos }
  match c {
    Some('`' | '$') => (@lexer.take_while(line, from, word), Some("meta"), None)
    Some('\'' | '"' as q) => {
      self.string_quote = Some(q)
      self.string(line, from, q)
    }
    Some(p) if punctuation(p) =>
      (from, None, Some(p.to_int().unsafe_to_char().to_string()))
    Some('0'..<='9') =>
      (
        @lexer.take_while(line, from, c => {
          @lexer.ascii_word(c) || c is ('.' | '\'')
        }),
        Some("number"),
        None,
      )
    Some('-') if line.get(from) == Some('-') =>
      (line.length(), Some("comment"), None)
    Some(p) if operator(p) =>
      (@lexer.take_while(line, from, operator), Some("operator"), None)
    _ => {
      let end = if from >= 0 && from < line.length() {
        @lexer.take_while(line, from, word)
      } else {
        from
      }
      let (style, punc) = spelling(line, start, end)
      (end, style, punc)
    }
  }
}

///|
fn push_context(state : State, col : Int32, type_ : String) -> Ctx {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : State) -> Ctx {
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  state.context
}

///|
/// Read a single token at the host cursor.
pub fn State::read(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  origin : Int32,
  indentation : () -> Int32,
  column : () -> Int32,
) -> (Int32, String?) {
  let mut ctx = self.context
  if pos == origin {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    self.indented = indentation()
  }
  if pos >= 0 && pos < line.length() {
    let end = @tokenizer.whitespace_end(line, pos)
    if end > pos {
      return (end, None)
    }
  }
  let (end, style, cur_punc) = self.lex(line, start, pos)
  if style is Some("comment" | "meta") {
    return (end, style)
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(self))
  } else if cur_punc == Some("{") {
    ignore(push_context(self, column(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(self, column(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(self, column(), ")"))
  } else if cur_punc == Some("}") {
    while ctx.type_ == "statement" {
      ctx = pop_context(self)
    }
    if ctx.type_ == "}" {
      ctx = pop_context(self)
    }
    while ctx.type_ == "statement" {
      ctx = pop_context(self)
    }
  } else if cur_punc == Some(ctx.type_) {
    ignore(pop_context(self))
  } else if ctx.type_ == "}" ||
    ctx.type_ == "top" ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(self, column(), "statement"))
  }
  (end, style)
}

///|
pub fn State::indent(self : State, text_after : String) -> Int32 {
  if self.string_quote is Some(_) {
    return 0
  }
  let c = text_after.get(0)
  let ctx = self.context
  let closing = ctx.type_.length() == 1 && ctx.type_.get(0) == c
  if ctx.type_ == "statement" {
    ctx.indented + (if c == Some('{') { 0 } else { self.indent_unit })
  } else if ctx.align == Some(true) {
    ctx.column + (if closing { 0 } else { 1 })
  } else {
    ctx.indented + (if closing { 0 } else { self.indent_unit })
  }
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, 0, () => source.indentation(), () => {
      source.column(pos)
    })
  })
}

///|
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
  multi_line_strings~ : Bool = false,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(multi_line_strings~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
