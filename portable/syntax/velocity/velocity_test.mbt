///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @velocity.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "velocity over html" {
  inspect(
    show(
      (
        #|## comment
        #|#* block *#
        #|#set($x = "str $name")
        #|#if($x == 1)
        #|  $foreach.count $obj.method('a', 2)
        #|#elseif(!$y)
        #|  #[[ unparsed <b>$x</b> ]]#
        #|#end
        #|#@macro($a) text #{end}
        #|<a href="$link.url?id=${item.id}">$!{user.name}</a> \$escaped costs $5 #notadirective
        #|#foreach( $i in [1..3] )$list[$i].name#{else}none#end
        #|#set($map = {"a": $b.c($d,
        #|  "e $f"), "g": true})
        #|#**
        #| doc
        #|*#<p class="#if($on)on#end">
      ),
    ),
    content=(
      #|1|[comment ## comment]
      #|2|[comment #* block *#]
      #|3|[keyword #set][punctuation (][variable $x] [operator =] [string "str ][variable $name][string "][punctuation )]
      #|4|[keyword #if][punctuation (][variable $x] [operator ==] [number 1][punctuation )]
      #|5|  [variable+builtin $foreach][punctuation .][property count] [variable $obj][punctuation .][function method][punctuation (][string 'a'][punctuation ,] [number 2][punctuation )]
      #|6|[keyword #elseif][punctuation (][operator !][variable $y][punctuation )]
      #|7|  [meta #[[] unparsed [punctuation <][tag b][punctuation >]$x[punctuation </][tag b][punctuation >] [meta ]]#]
      #|8|[keyword #end]
      #|9|[keyword #@macro][punctuation (][variable $a][punctuation )] text [keyword #{end}]
      #|10|[punctuation <][tag a] [attribute href][operator =][string "][variable $link][punctuation .][property url][string ?id=][variable ${item][punctuation .][property id][variable }][string "][punctuation >][variable $!{user][punctuation .][property name][variable }][punctuation </][tag a][punctuation >] \$escaped costs $5 #notadirective
      #|11|[keyword #foreach][punctuation (] [variable $i] [keyword in] [punctuation [][number 1][operator ..][number 3][punctuation ]] [punctuation )][variable $list][punctuation [][variable $i][punctuation ].][property name][keyword #{else}]none[keyword #end]
      #|12|[keyword #set][punctuation (][variable $map] [operator =] [punctuation {][string "a"][punctuation :] [variable $b][punctuation .][function c][punctuation (][variable $d][punctuation ,]
      #|13|  [string "e ][variable $f][string "][punctuation ),] [string "g"][punctuation :] [variable+builtin+readonly true][punctuation })]
      #|14|[comment #**]
      #|15|[comment  doc]
      #|16|[comment *#][punctuation <][tag p] [attribute class][operator =][string "][keyword #if][punctuation (][variable $on][punctuation )][string on][keyword #end][string "][punctuation >]
      #|
    ),
  )
}
