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

///|
/// A braced reference with properties inside parameters closes at its own
/// `}`, and the parameters go on (agy review: they leaked into HTML).
test "velocity braced reference in parameters" {
  inspect(
    show(
      (
        #|#if(${user.name} == "a")y#end
        #|<p class="#if(${a.b} == "x")y#end">
        #|#set($m = {"k": ${a.m($b)}, "j": ${c[0]}})<i>
      ),
    ),
    content=(
      #|1|[keyword #if][punctuation (][variable ${user][punctuation .][property name][variable }] [operator ==] [string "a"][punctuation )]y[keyword #end]
      #|2|[punctuation <][tag p] [attribute class][operator =][string "][keyword #if][punctuation (][variable ${a][punctuation .][property b][variable }] [operator ==] [string "x"][punctuation )][string y][keyword #end][string "][punctuation >]
      #|3|[keyword #set][punctuation (][variable $m] [operator =] [punctuation {][string "k"][punctuation :] [variable ${a][punctuation .][function m][punctuation (][variable $b][punctuation )},] [string "j"][punctuation :] [variable ${c][punctuation [][number 0][punctuation ]}})<][tag i][punctuation >]
      #|
    ),
  )
}

///|
/// Braced directives take parameters as unbraced ones do, and the
/// directives without parameters leave a following `(` as text, as in
/// CodeMirror, where `#end`, `#else`, `#break` and `#stop` are plain
/// keywords.
test "velocity directive parameters" {
  inspect(
    show(
      (
        #|#{if}($x == 1)a#{end}
        #|#{set}($tag = "<div")
        #|#if($a)yes#end (don't)
        #|#{else}(x) #break(y) #stop (z)
        #|<p>next</p>
      ),
    ),
    content=(
      #|1|[keyword #{if}][punctuation (][variable $x] [operator ==] [number 1][punctuation )]a[keyword #{end}]
      #|2|[keyword #{set}][punctuation (][variable $tag] [operator =] [string "<div"][punctuation )]
      #|3|[keyword #if][punctuation (][variable $a][punctuation )]yes[keyword #end] (don't)
      #|4|[keyword #{else}](x) [keyword #break](y) [keyword #stop] (z)
      #|5|[punctuation <][tag p][punctuation >]next[punctuation </][tag p][punctuation >]
      #|
    ),
  )
}

///|
/// `##` and `#* *#` comments between parameters, as in CodeMirror.
test "velocity comments in parameters" {
  inspect(
    show(
      (
        #|#set($map = {
        #|  ## don't break
        #|  "a": 1 #* inline *#
        #|  #* across
        #|  lines ' *# "b": 2
        #|})
        #|<p>x</p>
      ),
    ),
    content=(
      #|1|[keyword #set][punctuation (][variable $map] [operator =] [punctuation {]
      #|2|  [comment ## don't break]
      #|3|  [string "a"][punctuation :] [number 1] [comment #* inline *#]
      #|4|  [comment #* across]
      #|5|[comment   lines ' *#] [string "b"][punctuation :] [number 2]
      #|6|[punctuation })]
      #|7|[punctuation <][tag p][punctuation >]x[punctuation </][tag p][punctuation >]
      #|
    ),
  )
}
