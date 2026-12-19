///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "ruby" => Some(@ruby.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String) -> String {
  let tokenizer = @haml.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "haml" {
  inspect(
    show(
      (
        #|!!! 5
        #|%html{lang: "en"}
        #|  %head
        #|    %title= @title
        #|  %body
        #|    -# silent comment
        #|      still silent
        #|    / html comment
        #|      nested
        #|    #main.container{data: {id: 42}}
        #|      %h1.title Hello #{@name}!
        #|      - @items.each do |item|
        #|        %li= link_to item.name,
        #|          item_path(item)
        #|      %p{class: 'note', id: "a}#{b}"} Text &amp; more
        #|      %a(href="/x" title='y') Link
        #|      %b{a: "x
        #|         y}"} done
        #|      <script>var x = 1;</script>
        #|      \= escaped
      ),
    ),
    content=(
      #|1|[tag !!! 5]
      #|2|[tag %html][punctuation {][variable+readonly lang:] [string "en"]}
      #|3|  [tag %head]
      #|4|    [tag %title=] [variable @title]
      #|5|  [tag %body]
      #|6|    [comment -# silent comment]
      #|7|      [comment still silent]
      #|8|    [comment / html comment]
      #|9|      [comment nested]
      #|10|    [attribute #main.container][punctuation {][variable+readonly data:] [punctuation {][variable+readonly id:] [number 42]}}
      #|11|      [tag %h1][attribute .title] Hello #{@name}!
      #|12|      [operator -] [variable @items][punctuation .][property each] [keyword do] [punctuation |][variable+declaration item][punctuation |]
      #|13|        [tag %li=] [variable link_to] [variable item][punctuation .][property name][punctuation ,]
      #|14|          [function item_path][punctuation (][variable item][punctuation )]
      #|15|      [tag %p][punctuation {][variable+readonly class:] [string 'note'][punctuation ,] [variable+readonly id:] [string "a}][escape #{][variable b][escape }][string "]} Text [escape &amp;] more
      #|16|      [tag %a][punctuation (][variable href][operator =][string "/x"] [variable title][operator =][string 'y']) Link
      #|17|      [tag %b][punctuation {][variable+readonly a:] [string "x]
      #|18|         [string y}"]} done
      #|19|      [punctuation <][tag script][punctuation >][keyword var] [variable+declaration x] [operator =] [number 1][punctuation ;</][tag script][punctuation >]
      #|20|      \= escaped
      #|
    ),
  )
}

///|
test "without ruby" {
  let tokenizer = @haml.mode().tokenizer()
  let source =
    #|%p{a: 1} text
    #|= x
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[tag %p]{a: 1} text
      #|2|= x
      #|
    ),
  )
}

///|
test "a string in an interpolation may hold the closing brace" {
  // As in CodeMirror, the attributes end at the `}` outside every string,
  // even across lines, and Ruby's state after them is clean.
  inspect(
    show(
      (
        #|%p{a: "x#{"}"}"} text
        #|- x = 1
        #|%a{b: "c
        #|  #{"}"}d"} e
      ),
    ),
    content=(
      #|1|[tag %p][punctuation {][variable+readonly a:] [string "x][escape #{][string "}"][escape }][string "]} text
      #|2|[operator -] [variable x] [operator =] [number 1]
      #|3|[tag %a][punctuation {][variable+readonly b:] [string "c]
      #|4|  [escape #{][string "}"][escape }][string d"]} e
      #|
    ),
  )
}
