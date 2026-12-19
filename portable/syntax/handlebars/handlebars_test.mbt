///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @handlebars.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "handlebars over html" {
  inspect(
    show(
      (
        #|<div class="{{cls}}">
        #|  {{#each items as |i|}}<b>{{i}}</b>{{/each}}
        #|</div>
        #|{{#if a}}
        #|  {{! comment }} {{!-- long }} still --}}
        #|  {{> partial name="x" n=1}}
        #|  {{{raw}}} {{else}} {{/if}}
        #|{{foo.bar baz true null 12}}
        #|{{~#with ../parent.name as |p|~}}{{@index}} {{this}}{{/with}}
        #|{{{{raw}}}}<b>{{not parsed}}</b>{{{{/raw}}}}
        #|\{{literal}} {{helper (sub "a" -1.5) key=value}}
        #|{{!
        #|  multi-line
        #|}}<i>
      ),
    ),
    content=(
      #|1|[punctuation <][tag div] [attribute class][operator =][string "][tag {{][variable cls][tag }}][string "][punctuation >]
      #|2|  [tag {{][keyword #each] [variable items] [keyword as] [punctuation |][variable i][punctuation |][tag }}][punctuation <][tag b][punctuation >][tag {{][variable i][tag }}][punctuation </][tag b][punctuation >][tag {{][keyword /each][tag }}]
      #|3|[punctuation </][tag div][punctuation >]
      #|4|[tag {{][keyword #if] [variable a][tag }}]
      #|5|  [comment {{! comment }}] [comment {{!-- long }} still --}}]
      #|6|  [tag {{][keyword >] [variable partial] [attribute name][operator =][string "x"] [attribute n][operator =][number 1][tag }}]
      #|7|  [tag {{{][variable raw][tag }}}] [tag {{][keyword else][tag }}] [tag {{][keyword /if][tag }}]
      #|8|[tag {{][variable foo.bar] [variable baz] [variable+builtin+readonly true] [variable+builtin+readonly null] [number 12][tag }}]
      #|9|[tag {{~][keyword #with] [variable ../parent.name] [keyword as] [punctuation |][variable p][punctuation |][tag ~}}{{][variable+builtin @index][tag }}] [tag {{][keyword this][tag }}{{][keyword /with][tag }}]
      #|10|[tag {{{{][variable raw][tag }}}}][punctuation <][tag b][punctuation >]{{not parsed}}[punctuation </][tag b][punctuation >][tag {{{{][keyword /raw][tag }}}}]
      #|11|\{{literal}} [tag {{][variable helper] [punctuation (][variable sub] [string "a"] [number -1.5][punctuation )] [attribute key][operator =][variable value][tag }}]
      #|12|[comment {{!]
      #|13|[comment   multi-line]
      #|14|[comment }}][punctuation <][tag i][punctuation >]
      #|
    ),
  )
}

///|
/// A raw block ends at its end tag even after a backslash, since
/// Handlebars reads raw content verbatim. Outside a raw block, `\{{`
/// escapes two braces only: Handlebars' lexer ends escaped content at the
/// next `{{`, so `\{{{{raw}}}}` is `{{`, the mustache `{{raw}}`, and `}}`.
test "handlebars escapes and raw blocks" {
  inspect(
    show(
      (
        #|\{{{{raw}}}} after <b>
        #|{{{{raw}}}} {{x}} \{{{{/raw}}}} <i> {{{{/raw}}}}
        #|{{{{raw}}}} {{{{/rawx}}}} {{{{/raw}}}} {{y}}
      ),
    ),
    content=(
      #|1|\{{[tag {{][variable raw][tag }}]}} after [punctuation <][tag b][punctuation >]
      #|2|[tag {{{{][variable raw][tag }}}}] {{x}} \[tag {{{{][keyword /raw][tag }}}}] [punctuation <][tag i][punctuation >] [tag {{{{][keyword /raw][tag }}}}]
      #|3|[tag {{{{][variable raw][tag }}}}] {{{{/rawx}}}} [tag {{{{][keyword /raw][tag }}}}] [tag {{][variable y][tag }}]
      #|
    ),
  )
}
