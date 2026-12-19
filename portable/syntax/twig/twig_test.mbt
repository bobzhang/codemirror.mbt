///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @twig.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "twig over html" {
  inspect(
    show(
      (
        #|{% block content %}
        #|  {{ user.name|upper ~ "!" }}
        #|  {# comment #}
        #|  {% for i in 1..10 %}{{ i is even }}{% endfor %}
        #|{%- if a == true -%}x{% endif %}
        #|<div>{{ x }}</div>
        #|{% if y %}<b>z</b>{% endif %}
        #|{% verbatim %}{{ not twig }}{% endverbatim %}
        #|{{~ "a\"b" ~}}
      ),
    ),
    content=(
      #|1|[tag {%] [keyword block] [variable content] [tag %}]
      #|2|  [tag {{] [variable user][punctuation .][property name][operator |][function upper] [operator ~] [string "!"] [tag }}]
      #|3|  [comment {# comment #}]
      #|4|  [tag {%] [keyword for] [variable i] [keyword in] [number 1][operator ..][number 10] [tag %}{{] [variable i] [keyword is] [variable+builtin+readonly even] [tag }}{%] [keyword endfor] [tag %}]
      #|5|[tag {%-] [keyword if] [variable a] [operator ==] [variable+builtin+readonly true] [tag -%}]x[tag {%] [keyword endif] [tag %}]
      #|6|[punctuation <][tag div][punctuation >][tag {{] [variable x] [tag }}][punctuation </][tag div][punctuation >]
      #|7|[tag {%] [keyword if] [variable y] [tag %}][punctuation <][tag b][punctuation >]z[punctuation </][tag b][punctuation >][tag {%] [keyword endif] [tag %}]
      #|8|[tag {%] [keyword verbatim] [tag %}]{{ not twig }}[tag {%] [keyword endverbatim] [tag %}]
      #|9|[tag {{~] [string "a\"b"] [tag ~}}]
      #|
    ),
  )
}

///|
/// The range operator `..` leaves what follows a variable or a constant,
/// not a property, as in CodeMirror.
test "twig range" {
  inspect(
    show("{% for i in 1..n %}{{ a..b }}{{ 1..true }}{{ x.y }}"),
    content=(
      #|1|[tag {%] [keyword for] [variable i] [keyword in] [number 1][operator ..][variable n] [tag %}{{] [variable a][operator ..][variable b] [tag }}{{] [number 1][operator ..][variable+builtin+readonly true] [tag }}{{] [variable x][punctuation .][property y] [tag }}]
      #|
    ),
  )
}

///|
/// Twig's two-word tests are constants, as in CodeMirror.
test "twig two-word tests" {
  inspect(
    show(
      "{{ x is same as(false) }}{% if x is divisible  by(3) %}{% if x is sameas(1) %}{{ same }}",
    ),
    content=(
      #|1|[tag {{] [variable x] [keyword is] [variable+builtin+readonly same as][punctuation (][variable+builtin+readonly false][punctuation )] [tag }}{%] [keyword if] [variable x] [keyword is] [variable+builtin+readonly divisible  by][punctuation (][number 3][punctuation )] [tag %}{%] [keyword if] [variable x] [keyword is] [variable+builtin+readonly sameas][punctuation (][number 1][punctuation )] [tag %}{{] [variable same] [tag }}]
      #|
    ),
  )
}
