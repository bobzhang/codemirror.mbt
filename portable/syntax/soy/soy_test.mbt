///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @soy.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "soy over html" {
  inspect(
    show(
      (
        #|{namespace demo.templates}
        #|/** Greets a person. */
        #|{template .hello}
        #|  {@param name: string}
        #|  {@param? count: int}
        #|  // line comment
        #|  <div class="greeting">
        #|    Hello {$name}!
        #|    {if $count > 0}
        #|      You have {$count} new {plural $count}{case 1}message{default}messages{/plural}.
        #|    {elseif not $count}
        #|      Nothing.
        #|    {/if}
        #|    {for $i in range(3)}<span>{$i}</span>{/for}
        #|    {call .footer}{param year: 2024 /}{/call}
        #|    {literal}{not a command}{/literal}
        #|  </div>
        #|{/template}
        #|{template .styles kind="css"}
        #|  a {lb} color: red; {rb} /* soy comment */
        #|{/template}
        #|{template .text kind="text"}
        #|  <b>{$x |escapeHtml} http://example.com</b>
        #|{/template}
        #|{let $list: [1, 2.5e3, 0xff, 'a\'b', null] /}{let $t kind="html"}<i>{$list[0]}</i>{/let}<p>
      ),
    ),
    content=(
      #|1|[keyword {namespace] [variable demo.templates][keyword }]
      #|2|[comment /** Greets a person. */]
      #|3|[keyword {template] [variable+declaration .hello][keyword }]
      #|4|  [keyword {@param] [variable+declaration name][punctuation :] [type string][keyword }]
      #|5|  [keyword {@param?] [variable+declaration count][punctuation :] [type int][keyword }]
      #|6|  [comment // line comment]
      #|7|  [punctuation <][tag div] [attribute class][operator =][string "greeting"][punctuation >]
      #|8|    Hello [keyword {][variable $name][keyword }]!
      #|9|    [keyword {if] [variable $count] [operator >] [number 0][keyword }]
      #|10|      You have [keyword {][variable $count][keyword }] new [keyword {plural] [variable $count][keyword }{case] [number 1][keyword }]message[keyword {default}]messages[keyword {/plural}].
      #|11|    [keyword {elseif] [keyword not] [variable $count][keyword }]
      #|12|      Nothing.
      #|13|    [keyword {/if}]
      #|14|    [keyword {for] [variable+declaration $i] [keyword in] [function range][punctuation (][number 3][punctuation )][keyword }][punctuation <][tag span][punctuation >][keyword {][variable $i][keyword }][punctuation </][tag span][punctuation >][keyword {/for}]
      #|15|    [keyword {call] [variable .footer][keyword }{param] [property year][punctuation :] [number 2024] [keyword /}{/call}]
      #|16|    [keyword {literal}]{not a command}[keyword {/literal}]
      #|17|  [punctuation </][tag div][punctuation >]
      #|18|[keyword {/template}]
      #|19|[keyword {template] [variable+declaration .styles] [attribute kind][operator =][string "css"][keyword }]
      #|20|  a [keyword {lb}] color: red; [keyword {rb}] [comment /* soy comment */]
      #|21|[keyword {/template}]
      #|22|[keyword {template] [variable+declaration .text] [attribute kind][operator =][string "text"][keyword }]
      #|23|  <b>[keyword {][variable $x] [operator |][function escapeHtml][keyword }] http://example.com</b>
      #|24|[keyword {/template}]
      #|25|[keyword {let] [variable+declaration $list][punctuation :] [punctuation [][number 1][punctuation ,] [number 2.5e3][punctuation ,] [number 0xff][punctuation ,] [string 'a\'b'][punctuation ,] [variable+builtin+readonly null][punctuation ]] [keyword /}{let] [variable+declaration $t] [attribute kind][operator =][string "html"][keyword }][punctuation <][tag i][punctuation >][keyword {][variable $list][punctuation [][number 0][punctuation ]][keyword }][punctuation </][tag i][punctuation >][keyword {/let}][punctuation <][tag p][punctuation >]
      #|
    ),
  )
}
