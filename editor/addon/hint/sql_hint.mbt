// SQL hints (port of addon/hint/sql-hint.js). Tables and columns are the
// user's JS objects (which the original annotates in place).

///|
priv struct SqlCtx {
  cm : Editor
  tables : JsVal
  mut default_table : JsVal
  keywords : JsVal
  identifier_quote : String
}

///|
extern "js" fn is_array(v : JsVal) -> Bool = "(v) => Object.prototype.toString.call(v) == '[object Array]'"

///|
fn item_text(item : JsVal) -> String {
  if item.is_string() {
    item.as_string()
  } else {
    item.get("text").as_string()
  }
}

///|
fn wrap_table(name : String, value : JsVal) -> JsVal {
  let value = if is_array(value) {
    let o = JsVal::object()
    o.set("columns", value)
    o
  } else {
    value
  }
  if !value.get("text").truthy() {
    value.set("text", str_js(name))
  }
  value
}

///|
extern "js" fn to_upper(s : String) -> String = "(s) => s.toUpperCase()"

///|
fn parse_tables(input : JsVal) -> JsVal {
  let result = JsVal::object()
  if is_array(input) {
    for i = input.length() - 1; i >= 0; i = i - 1 {
      let item = input.index(i)
      result.set(to_upper(item_text(item)), wrap_table(item_text(item), item))
    }
  } else if input.truthy() {
    for name in for_in_keys(input) {
      result.set(to_upper(name), wrap_table(name, input.get(name)))
    }
  }
  result
}

///|
fn get_table(ctx : SqlCtx, name : String) -> JsVal {
  ctx.tables.get(to_upper(name))
}

///|
extern "js" fn shallow_clone(o : JsVal) -> JsVal =
  #|(object) => { var result = {}; for (var key in object) if (object.hasOwnProperty(key)) result[key] = object[key]; return result }

///|
fn sql_match(string : String, word : JsVal) -> Bool {
  let len = string.length()
  let sub = substr(item_text(word), 0, len)
  to_upper(string) == to_upper(sub)
}

///|
fn add_matches(
  result : Array[JsVal],
  search : String,
  wordlist : JsVal,
  formatter : (JsVal) -> JsVal,
) -> Unit {
  if is_array(wordlist) {
    for i in 0..<wordlist.length() {
      if sql_match(search, wordlist.index(i)) {
        result.push(formatter(wordlist.index(i)))
      }
    }
  } else {
    for word in keys_of(wordlist) {
      let mut val = wordlist.get(word)
      if !val.truthy() || val.strict_eq(JsVal::from_bool(true)) {
        val = str_js(word)
      } else if val.get("displayText").truthy() {
        let o = JsVal::object()
        o.set("text", val.get("text"))
        o.set("displayText", val.get("displayText"))
        val = o
      } else {
        val = val.get("text")
      }
      if sql_match(search, val) {
        result.push(formatter(val))
      }
    }
  }
}

///|
extern "js" fn split_join_clean(name : String, q : String) -> String =
  #|(name, identifierQuote) => {
  #|  var nameParts = name.split(identifierQuote + identifierQuote);
  #|  for (var i = 0; i < nameParts.length; i++)
  #|    nameParts[i] = nameParts[i].replace(new RegExp(identifierQuote, "g"), "");
  #|  return nameParts.join(identifierQuote);
  #|}

///|
fn clean_name(ctx : SqlCtx, name : String) -> String {
  // Get rid name from identifierQuote and preceding dot(.)
  let name = if @js.str_char_at(name, 0) == "." {
    substr(name, 1, name.length())
  } else {
    name
  }
  // replace duplicated identifierQuotes with single identifierQuotes and
  // remove single identifierQuotes
  split_join_clean(name, ctx.identifier_quote)
}

///|
extern "js" fn quote_parts(text : String, q : String) -> String =
  #|(text, identifierQuote) => {
  #|  var nameParts = text.split(".");
  #|  for (var i = 0; i < nameParts.length; i++)
  #|    nameParts[i] = identifierQuote +
  #|      nameParts[i].replace(new RegExp(identifierQuote, "g"), identifierQuote + identifierQuote) +
  #|      identifierQuote;
  #|  return nameParts.join(".");
  #|}

///|
fn insert_identifier_quotes(ctx : SqlCtx, name : JsVal) -> JsVal {
  let escaped = quote_parts(item_text(name), ctx.identifier_quote)
  if name.is_string() {
    return str_js(escaped)
  }
  let name = shallow_clone(name)
  name.set("text", str_js(escaped))
  name
}

///|
fn name_completion(
  ctx : SqlCtx,
  cur : Pos,
  token : HintToken,
  result : Array[JsVal],
) -> Int32 {
  let editor = ctx.cm
  // Try to complete table, column names and return start position of
  // completion
  let mut use_identifier_quotes = false
  let name_parts : Array[String] = []
  let mut start = token.start
  let mut cont = true
  let mut token = token
  while cont {
    cont = @js.str_char_at(token.string, 0) == "."
    use_identifier_quotes = use_identifier_quotes ||
      @js.str_char_at(token.string, 0) == ctx.identifier_quote
    start = token.start
    name_parts.insert(0, clean_name(ctx, token.string))
    token = hint_token(editor.get_token_at(Pos::new(cur.line, token.start)))
    if token.string == "." {
      cont = true
      token = hint_token(editor.get_token_at(Pos::new(cur.line, token.start)))
    }
  }
  let quote_fmt = (w : JsVal) => {
    if use_identifier_quotes {
      insert_identifier_quotes(ctx, w)
    } else {
      w
    }
  }
  // Try to complete table names
  let string = name_parts.join(".")
  add_matches(result, string, ctx.tables, quote_fmt)
  // Try to complete columns from defaultTable
  add_matches(result, string, ctx.default_table, quote_fmt)
  // Try to complete columns
  let string = name_parts.pop().unwrap_or("")
  let mut table = name_parts.join(".")
  let mut alias = false
  let alias_table = table
  // Check if table is available. If not, find table by Alias
  if !get_table(ctx, table).truthy() {
    let old_table = table
    table = find_table_by_alias(ctx, table)
    if table != old_table {
      alias = true
    }
  }
  let mut columns = get_table(ctx, table)
  if columns.truthy() && columns.get("columns").truthy() {
    columns = columns.get("columns")
  }
  if columns.truthy() {
    add_matches(result, string, columns, w => {
      let table_insert = if alias { alias_table } else { table }
      let w = if w.is_string() {
        str_js(table_insert + "." + w.as_string())
      } else {
        let c = shallow_clone(w)
        c.set("text", str_js(table_insert + "." + c.get("text").as_string()))
        c
      }
      quote_fmt(w)
    })
  }
  start
}

///|
let ws_split_re : RegExp = RegExp::new("\\s+")

///|
let strip_re : RegExp = RegExp::new("[`,;]", flags="g")

///|
fn find_table_by_alias(ctx : SqlCtx, alias : String) -> String {
  let editor = ctx.cm
  let doc = editor.get_doc()
  let full_query = doc.get_value()
  let alias_upper_case = to_upper(alias)
  let mut previous_word = ""
  let mut table = ""
  let separator = []
  // add separator
  let mut index_of_separator = @js.str_index_of(full_query, ";", 0)
  while index_of_separator != -1 {
    separator.push(doc.pos_from_index(index_of_separator))
    index_of_separator = @js.str_index_of(
      full_query,
      ";",
      index_of_separator + 1,
    )
  }
  separator.insert(0, Pos::new(0, 0))
  separator.push(
    Pos::new(
      editor.last_line(),
      editor.get_line(editor.last_line()).unwrap_or("").length(),
    ),
  )
  // find valid range
  let mut prev_item : Pos? = None
  let current = editor.get_cursor()
  let mut valid_start : Pos? = Some(Pos::new(0, 0))
  let mut valid_end = Pos::new(editor.last_line(), 1 << 30)
  for sep in separator {
    if (prev_item is None || @selection.cmp(current, prev_item.unwrap()) > 0) &&
      @selection.cmp(current, sep) <= 0 {
      valid_start = prev_item
      valid_end = sep
      break
    }
    prev_item = Some(sep)
  }
  match valid_start {
    Some(vs) => {
      let query = doc.get_range_lines(vs, valid_end)
      for line_text in query {
        for w in ws_split_re.split(line_text) {
          if w == "" {
            continue
          }
          let word = strip_re.replace(w, "")
          let word_upper_case = to_upper(word)
          if word_upper_case == alias_upper_case &&
            get_table(ctx, previous_word).truthy() {
            table = previous_word
          }
          if word_upper_case != "AS" {
            previous_word = word
          }
        }
        if table != "" {
          break
        }
      }
    }
    None => ()
  }
  table
}

///|
fn mode_conf(editor : Editor, field : String) -> Json? {
  let from_mode = match
    editor.get_mode_at(editor.get_cursor()).get_prop("config") {
    Some(Object(o)) => o.get(field)
    _ => None
  }
  match from_mode {
    Some(v) if v != Json::null() &&
      v != Json::boolean(false) &&
      v != Json::string("") => Some(v)
    _ => @mode.resolve_mode(@mode.ModeSpec::new("text/x-sql")).get(field)
  }
}

///|
let token_word_re : RegExp = RegExp::new("^[.`\"'\\w@][\\w$#]*$")

///|
/// Complete SQL keywords, tables (`options.tables`) and columns.
pub fn sql_hint(editor : Editor, options : JsVal) -> JsVal {
  let opt_get = (k : String) => {
    if options.truthy() {
      options.get(k)
    } else {
      JsVal::undefined()
    }
  }
  let keywords = match mode_conf(editor, "keywords") {
    Some(k) => @jsapi.json_value_to_js(k)
    None => JsVal::array()
  }
  let identifier_quote = match mode_conf(editor, "identifierQuote") {
    Some(String(q)) => q
    _ => "`"
  }
  let ctx : SqlCtx = {
    cm: editor,
    tables: parse_tables(opt_get("tables")),
    default_table: JsVal::undefined(),
    keywords,
    identifier_quote,
  }
  let default_table_name = opt_get("defaultTable")
  let disable_keywords = opt_get("disableKeywords").truthy()
  if default_table_name.truthy() {
    ctx.default_table = get_table(ctx, default_table_name.as_string())
    if !ctx.default_table.truthy() {
      ctx.default_table = str_js(
        find_table_by_alias(ctx, default_table_name.as_string()),
      )
    }
  }
  if !ctx.default_table.truthy() {
    ctx.default_table = JsVal::array()
  }
  if ctx.default_table.get("columns").truthy() {
    ctx.default_table = ctx.default_table.get("columns")
  }
  let cur = editor.get_cursor()
  let result : Array[JsVal] = []
  let token = hint_token(editor.get_token_at(cur))
  if token.end > cur.ch {
    token.end = cur.ch
    token.string = @js.str_slice(token.string, 0, cur.ch - token.start)
  }
  let (start0, end, search) = if token_word_re.matches(token.string) {
    (token.start, token.end, token.string)
  } else {
    (cur.ch, cur.ch, "")
  }
  let mut start = start0
  if @js.str_char_at(search, 0) == "." ||
    @js.str_char_at(search, 0) == identifier_quote {
    start = name_completion(ctx, cur, token, result)
  } else {
    let object_or_class = (w : JsVal, class_name : String) => {
      if !w.is_string() && w.type_of() == "object" {
        w.set("className", str_js(class_name))
        w
      } else {
        let o = JsVal::object()
        o.set("text", w)
        o.set("className", str_js(class_name))
        o
      }
    }
    add_matches(result, search, ctx.default_table, w => {
      object_or_class(w, "CodeMirror-hint-table CodeMirror-hint-default-table")
    })
    add_matches(result, search, ctx.tables, w => {
      object_or_class(w, "CodeMirror-hint-table")
    })
    if !disable_keywords {
      add_matches(result, search, ctx.keywords, w => {
        object_or_class(
          str_js(to_upper(w.as_string())),
          "CodeMirror-hint-keyword",
        )
      })
    }
  }
  result_js(result, Pos::new(cur.line, start), Pos::new(cur.line, end))
}

///|
fn init {
  register_hint("sql", sql_hint)
}
