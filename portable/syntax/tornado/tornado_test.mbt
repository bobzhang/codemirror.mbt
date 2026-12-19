///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @tornado.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "tornado over html" {
  inspect(
    show(
      (
        #|<html>
        #|{% if x %}<b>{{ name }}</b>{% end %}
        #|{# comment #}
        #|<p class="a">{{ escape(y) }}</p>
        #|{{! not a tag }} {% comment this is ignored %}
        #|{{ [i for i in range(3) if i > None] }}
      ),
    ),
    content=(
      #|1|[punctuation <][tag html][punctuation >]
      #|2|[tag {%] [keyword if] [variable x] [tag %}][punctuation <][tag b][punctuation >][tag {{] [variable name] [tag }}][punctuation </][tag b][punctuation >][tag {%] [keyword end] [tag %}]
      #|3|[comment {# comment #}]
      #|4|[punctuation <][tag p] [attribute class][operator =][string "a"][punctuation >][tag {{] [function escape][punctuation (][variable y][punctuation )] [tag }}][punctuation </][tag p][punctuation >]
      #|5|[escape {{!] not a tag }} [tag {%] [keyword comment][comment  this is ignored ][tag %}]
      #|6|[tag {{] [punctuation [][variable i] [keyword for] [variable i] [keyword in] [function range][punctuation (][number 3][punctuation )] [keyword if] [variable i] [operator >] [variable+builtin+readonly None][punctuation ]] [tag }}]
      #|
    ),
  )
}
