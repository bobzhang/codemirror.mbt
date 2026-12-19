///|
/// Highlight `source`, with the text between tags as HTML: the tests use
/// the `html` fallback, so they need no `htmlmixed`.
fn show(source : String) -> String {
  let tokenizer = @smarty.mode(resolve=name => {
    match name {
      "html" => Some(@xml.mode(html=true).tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "smarty over html" {
  inspect(
    show(
      (
        #|{* comment *}
        #|<div>{$name|upper} {if $x > 1}yes{/if}
        #|{include file="x.tpl" var='a'}
        #|{$obj.prop} {$arr[0]} {foreach $items as $i}{$i@index}{/foreach}</div>
        #|<p class="x">{$a} { not smarty }</p>
        #|{function name=f}{/function}
        #|<style>a { color: red; } b {}</style>
        #|{literal}<script>if (x) {y()}</script>{/literal}
        #|{$smarty.get.page|default:1} {$o->method($a, "s")} {#title#}
        #|{*
        #|  multi-line
        #|*}<i title="{$t|escape:'html'}">
      ),
    ),
    content=(
      #|1|[comment {* comment *}]
      #|2|[punctuation <][tag div][punctuation >][tag {][variable $name][operator |][function upper][tag }] [tag {][keyword if] [variable $x] [operator >] [number 1][tag }]yes[tag {][keyword /if][tag }]
      #|3|[tag {][keyword include] [attribute file][operator =][string "x.tpl"] [attribute var][operator =][string 'a'][tag }]
      #|4|[tag {][variable $obj][punctuation .][property prop][tag }] [tag {][variable $arr][punctuation [][number 0][punctuation ]][tag }] [tag {][keyword foreach] [variable $items] [keyword as] [variable $i][tag }{][variable $i][property @index][tag }{][keyword /foreach][tag }][punctuation </][tag div][punctuation >]
      #|5|[punctuation <][tag p] [attribute class][operator =][string "x"][punctuation >][tag {][variable $a][tag }] { not smarty }[punctuation </][tag p][punctuation >]
      #|6|[tag {][keyword function] [attribute name][operator =][variable f][tag }{][keyword /function][tag }]
      #|7|[punctuation <][tag style][punctuation >]a { color: red; } b {}[punctuation </][tag style][punctuation >]
      #|8|[tag {][keyword literal][tag }][punctuation <][tag script][punctuation >]if (x) {y()}[punctuation </][tag script][punctuation >][tag {][keyword /literal][tag }]
      #|9|[tag {][variable+builtin $smarty][punctuation .][property get][punctuation .][property page][operator |][function default][punctuation :][number 1][tag }] [tag {][variable $o][operator ->][property method][punctuation (][variable $a][punctuation ,] [string "s"][punctuation )][tag }] [tag {][variable #title#][tag }]
      #|10|[comment {*]
      #|11|[comment   multi-line]
      #|12|[comment *}][punctuation <][tag i] [attribute title][operator =][string "][tag {][variable $t][operator |][function escape][punctuation :][string 'html'][tag }][string "][punctuation >]
      #|
    ),
  )
}

///|
/// An array modifier, `|@name`, is a modifier, as in CodeMirror.
test "smarty array modifier" {
  inspect(
    show("{$items|@count} {$x|@json_encode:1|escape}"),
    content=(
      #|1|[tag {][variable $items][operator |][function @count][tag }] [tag {][variable $x][operator |][function @json_encode][punctuation :][number 1][operator |][function escape][tag }]
      #|
    ),
  )
}
