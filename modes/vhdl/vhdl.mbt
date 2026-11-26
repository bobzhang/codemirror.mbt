// VHDL mode (port of mode/vhdl/vhdl.js).

///|
using @js {type RegExp}

///|
/// Comma-separated words, also in all caps and with a capital first letter.
fn words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, ",") {
    m[w] = ()
    m[@js.to_upper(w)] = ()
    m[@js.to_upper(@js.str_char_at(w, 0)) + @js.str_slice(w, 1, w.length())] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = words(
  "abs,access,after,alias,all,and,architecture,array,assert,attribute,begin,block," +
  "body,buffer,bus,case,component,configuration,constant,disconnect,downto,else,elsif,end,end block,end case," +
  "end component,end for,end generate,end if,end loop,end process,end record,end units,entity,exit,file,for," +
  "function,generate,generic,generic map,group,guarded,if,impure,in,inertial,inout,is,label,library,linkage," +
  "literal,loop,map,mod,nand,new,next,nor,null,of,on,open,or,others,out,package,package body,port,port map," +
  "postponed,procedure,process,pure,range,record,register,reject,rem,report,return,rol,ror,select,severity,signal," +
  "sla,sll,sra,srl,subtype,then,to,transport,type,unaffected,units,until,use,variable,wait,when,while,with,xnor,xor",
)

///|
let block_keywords : Map[String, Unit] = words(
  "architecture,entity,begin,case,port,else,elsif,end,for,function,if",
)

///|
let atoms : Map[String, Unit] = words("null")

///|
let operator_re : RegExp = RegExp::new(
  "[&|~><!\\)\\(*#%@+\\/=?\\:;}{,\\.\\^\\-\\[\\]]",
)

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let number_start_re : RegExp = RegExp::new("[\\d']")

///|
let number_re : RegExp = RegExp::new("[\\w\\.']")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct VhdlState {
  indent_unit : Int32
  multi_line_strings : Bool
  cur_punc : Ref[String?]
  /// The open string's quote, if inside a string.
  mut string_quote : String?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : VhdlState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "`" || ch == "$" {
    ignore(stream.eat_while_re(word_re))
    return Some("meta")
  }
  if ch == "\"" || ch == "'" {
    state.string_quote = Some(ch)
    return token_string(ch, stream, state)
  }
  if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    return None
  }
  if number_start_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if ch == "-" {
    if stream.eat("-") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  if keywords.contains(@js.to_lower(cur)) {
    if block_keywords.contains(cur) {
      state.cur_punc.val = Some("newstatement")
    }
    return Some("keyword")
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  Some("variable")
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  state : VhdlState,
) -> String? {
  let mut end = false
  while stream.next() is Some(next) {
    if next == quote {
      end = true
      break
    }
  }
  if end || !state.multi_line_strings {
    state.string_quote = None
  }
  Some(if quote == "\"" { "string-2" } else { "string" })
}

///|
fn push_context(state : VhdlState, col : Int32, type_ : String) -> Ctx {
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
fn pop_context(state : VhdlState) -> Ctx {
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
impl @mode.ModeState for VhdlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for VhdlState with fn token(self, stream) {
  let state = self
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
  }
  if stream.eat_space() {
    return None
  }
  state.cur_punc.val = None
  let style = match state.string_quote {
    Some(q) => token_string(q, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") || style == Some("meta") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(state))
  } else if cur_punc == Some("{") {
    ignore(push_context(state, stream.column(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, stream.column(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, stream.column(), ")"))
  } else if cur_punc == Some("}") {
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
    if ctx.type_ == "}" {
      ctx = pop_context(state)
    }
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
  } else if cur_punc == Some(ctx.type_) {
    ignore(pop_context(state))
  } else if ctx.type_ == "}" ||
    ctx.type_ == "top" ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for VhdlState with fn indent(self, text_after, _line) {
  if self.string_quote is Some(_) {
    return Some(0)
  }
  let first_char = @js.str_char_at(text_after, 0)
  let ctx = self.context
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" {
    Some(ctx.indented + (if first_char == "{" { 0 } else { self.indent_unit }))
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vhdl", (config, spec) => {
    let cur_punc : Ref[String?] = { val: None, }
    let multi_line_strings = spec.get_bool("multiLineStrings")
    @mode.Mode::new(
      "vhdl",
      basecolumn => {
        let st : VhdlState = {
          indent_unit: config.indent_unit,
          multi_line_strings,
          cur_punc,
          string_quote: None,
          context: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            type_: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
          start_of_line: true,
        }
        st
      },
      has_indent=true,
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-vhdl", @mode.ModeSpec::new("vhdl"))
}

///|
fn init {
  register()
}
