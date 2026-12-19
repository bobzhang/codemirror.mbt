///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @jinja2.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "jinja2 over html" {
  inspect(
    show(
      (
        #|{# comment #}
        #|{% for item in items if item.ok %}
        #|  {{ item.name|upper ~ "!" }} {{ x[0] + (y * 2) }}
        #|{%- endfor %}
        #|# if x == 1
        #|## line comment
        #|{{ true and 1.5 }}
        #|<style>#main { color: red }</style>
        #|# for a in (1,
        #|    2) :
        #|{% raw %}<b>{{ x }}</b>{% endraw %}
        #|{#- multi
        #|line -#}<i class="{{ cls }}">
      ),
    ),
    content=(
      #|1|[comment {# comment #}]
      #|2|[tag {%] [keyword for] [variable item] [keyword in] [variable items] [keyword if] [variable item][punctuation .][property ok] [tag %}]
      #|3|  [tag {{] [variable item][punctuation .][property name][operator |][function upper] [operator ~] [string "!"] [tag }}] [tag {{] [variable x][punctuation [][number 0][punctuation ]] [operator +] [punctuation (][variable y] [operator *] [number 2][punctuation )] [tag }}]
      #|4|[tag {%-] [keyword endfor] [tag %}]
      #|5|[tag #] [keyword if] [variable x] [operator ==] [number 1]
      #|6|[comment ## line comment]
      #|7|[tag {{] [variable+builtin+readonly true] [keyword and] [number 1.5] [tag }}]
      #|8|[punctuation <][tag style][punctuation >]#main { color: red }[punctuation </][tag style][punctuation >]
      #|9|[tag #] [keyword for] [variable a] [keyword in] [punctuation (][number 1][punctuation ,]
      #|10|    [number 2][punctuation )] [punctuation :]
      #|11|[tag {%] [keyword raw] [tag %}][punctuation <][tag b][punctuation >]{{ x }}[punctuation </][tag b][punctuation >][tag {%] [keyword endraw] [tag %}]
      #|12|[comment {#- multi]
      #|13|[comment line -#}][punctuation <][tag i] [attribute class][operator =][string "][tag {{] [variable cls] [tag }}][string "][punctuation >]
      #|
    ),
  )
}
