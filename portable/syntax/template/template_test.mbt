///|
let dialect : @template.Dialect = {
  keywords: ["if", "endif"],
  operators: ["and"],
  atoms: ["true"],
  atom_phrases: [],
  trim: "-",
  blocks: [{ open: "raw", close: "endraw", comment: false, }],
  line_syntax: false,
  escapes: false,
  comment_statements: [],
}

///|
test "the base is looked up lazily, once, htmlmixed first" {
  let asked : Array[String] = []
  let resolve = (name : String) => {
    asked.push(name)
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }
  let tokenizer = @template.curly("t", dialect, resolve~).tokenizer()
  // Building asks for nothing.
  debug_inspect(asked, content="[]")
  let source =
    #|<b>{{ x }}</b>
    #|
    #|{% if true and y %}<i>{% endif %}
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[punctuation <][tag b][punctuation >][tag {{] [variable x] [tag }}][punctuation </][tag b][punctuation >]
      #|2|
      #|3|[tag {%] [keyword if] [variable+builtin+readonly true] [keyword and] [variable y] [tag %}][punctuation <][tag i][punctuation >][tag {%] [keyword endif] [tag %}]
      #|
    ),
  )
  debug_inspect(
    asked,
    content=(
      #|["htmlmixed", "html"]
    ),
  )
}

///|
test "without a base the text stays plain" {
  let tokenizer = @template.curly("t", dialect).tokenizer()
  let source =
    #|<b>{{ x }}</b>{% raw %}<i>{{ y }}</i>{% endraw %}
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|<b>[tag {{] [variable x] [tag }}]</b>[tag {%] [keyword raw] [tag %}]<i>{{ y }}</i>[tag {%] [keyword endraw] [tag %}]
      #|
    ),
  )
}

///|
test "a base back in its initial state gives an equal template state" {
  let tokenizer = @template.curly("t", dialect, resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  let lines = @syntax.lines("<b>x</b>\n<a href=\"\nx\">\n")
  let (_, states) = tokenizer.tokenize_lines(lines[:], Abort)
  // Plain text leaves HTML where it started; an open attribute does not.
  assert_eq(states[1], tokenizer.initial)
  assert_true(states[2] != tokenizer.initial)
  assert_eq(states[3], tokenizer.initial)
}
