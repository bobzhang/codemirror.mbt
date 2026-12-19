///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @django.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "django over html" {
  inspect(
    show(
      (
        #|<ul>{% for item in items %}
        #|  <li class="x">{{ item.name|upper }} {{ 12.5 }} {{ 'str' }}</li>
        #|{% endfor %}</ul>
        #|{# comment #}
        #|{% comment %}block <b>x</b>{% endcomment %}
        #|{% if a == b and not c %}y{% endif %}
        #|{% verbatim %}<i>{{ raw }}</i>{% endverbatim %}
        #|<a href="{% url 'home' %}" title="{{ t|default:"x" }}">{{ block.super }}</a>
        #|{% comment "note" %}
        #|two lines
        #|{% endcomment %}<p>
      ),
    ),
    content=(
      #|1|[punctuation <][tag ul][punctuation >][tag {%] [keyword for] [variable item] [keyword in] [variable items] [tag %}]
      #|2|  [punctuation <][tag li] [attribute class][operator =][string "x"][punctuation >][tag {{] [variable item][punctuation .][property name][operator |][function upper] [tag }}] [tag {{] [number 12.5] [tag }}] [tag {{] [string 'str'] [tag }}][punctuation </][tag li][punctuation >]
      #|3|[tag {%] [keyword endfor] [tag %}][punctuation </][tag ul][punctuation >]
      #|4|[comment {# comment #}]
      #|5|[tag {%] [keyword comment] [tag %}][comment block <b>x</b>][tag {%] [keyword endcomment] [tag %}]
      #|6|[tag {%] [keyword if] [variable a] [operator ==] [variable b] [keyword and] [keyword not] [variable c] [tag %}]y[tag {%] [keyword endif] [tag %}]
      #|7|[tag {%] [keyword verbatim] [tag %}][punctuation <][tag i][punctuation >]{{ raw }}[punctuation </][tag i][punctuation >][tag {%] [keyword endverbatim] [tag %}]
      #|8|[punctuation <][tag a] [attribute href][operator =][string "][tag {%] [keyword url] [string 'home'] [tag %}][string "] [attribute title][operator =][string "][tag {{] [variable t][operator |][function default][punctuation :][string "x"] [tag }}][string "][punctuation >][tag {{] [variable block][punctuation .][property super] [tag }}][punctuation </][tag a][punctuation >]
      #|9|[tag {%] [keyword comment] [string "note"] [tag %}]
      #|10|[comment two lines]
      #|11|[tag {%] [keyword endcomment] [tag %}][punctuation <][tag p][punctuation >]
      #|
    ),
  )
}

///|
/// Boolean words are keywords in statements only, as in CodeMirror; `is`
/// is one too, since Django 1.10 has it in `{% if %}`.
test "django operators" {
  inspect(
    show("{{ and }}{{ a or b }}{% if x is not None and y in z %}"),
    content=(
      #|1|[tag {{] [variable and] [tag }}{{] [variable a] [variable or] [variable b] [tag }}{%] [keyword if] [variable x] [keyword is] [keyword not] [variable+builtin+readonly None] [keyword and] [variable y] [keyword in] [variable z] [tag %}]
      #|
    ),
  )
}
