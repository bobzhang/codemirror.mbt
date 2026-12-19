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

///|
/// A `/* */` comment inside a command may span lines and goes back to the
/// command, as in CodeMirror, whose comment state returns to the tag.
test "soy comment across lines in a command" {
  inspect(
    show(
      (
        #|{template .hello /*
        #|  multi-line comment
        #|*/ kind="text"}
        #|<b>
        #|{/template}
      ),
    ),
    content=(
      #|1|[keyword {template] [variable+declaration .hello] [comment /*]
      #|2|[comment   multi-line comment]
      #|3|[comment */] [attribute kind][operator =][string "text"][keyword }]
      #|4|<b>
      #|5|[keyword {/template}]
      #|
    ),
  )
}

///|
/// Every block command opens a frame, so a nested `{let}` without a `kind`
/// ends its own frame, not the enclosing one, as with CodeMirror's
/// contexts.
test "soy nested block without kind" {
  inspect(
    show(
      (
        #|{template .demo}
        #|  {let $a kind="text"}
        #|    {let $b}<i>{/let}
        #|    {let $c: 1 /}
        #|    <b>
        #|  {/let}
        #|  <b>
        #|{/template}
      ),
    ),
    content=(
      #|1|[keyword {template] [variable+declaration .demo][keyword }]
      #|2|  [keyword {let] [variable+declaration $a] [attribute kind][operator =][string "text"][keyword }]
      #|3|    [keyword {let] [variable+declaration $b][keyword }]<i>[keyword {/let}]
      #|4|    [keyword {let] [variable+declaration $c][punctuation :] [number 1] [keyword /}]
      #|5|    <b>
      #|6|  [keyword {/let}]
      #|7|  [punctuation <][tag b][punctuation >]
      #|8|[keyword {/template}]
      #|
    ),
  )
}

///|
/// A `kind=` whose value is on the next line does not switch, as in
/// CodeMirror.
test "soy kind split across lines" {
  inspect(
    show(
      (
        #|{template .styles
        #|  kind=
        #|  "text"}
        #|  <b>
        #|{/template}
      ),
    ),
    content=(
      #|1|[keyword {template] [variable+declaration .styles]
      #|2|  [attribute kind][operator =]
      #|3|  [string "text"][keyword }]
      #|4|  [punctuation <][tag b][punctuation >]
      #|5|[keyword {/template}]
      #|
    ),
  )
}

///|
/// Union and qualified parameter types are types, as in CodeMirror.
test "soy parameter types" {
  inspect(
    show(
      (
        #|{@param x: string|int}
        #|{@param y: foo.Bar}
        #|{@param? z: string|null = null}
      ),
    ),
    content=(
      #|1|[keyword {@param] [variable+declaration x][punctuation :] [type string][operator |][type int][keyword }]
      #|2|[keyword {@param] [variable+declaration y][punctuation :] [type foo][punctuation .][type Bar][keyword }]
      #|3|[keyword {@param?] [variable+declaration z][punctuation :] [type string][operator |][type null] [operator =] [variable+builtin+readonly null][keyword }]
      #|
    ),
  )
}

///|
/// Top-level imports, as in CodeMirror.
test "soy import" {
  inspect(
    show(
      (
        #|import {foo} from 'bar.soy';
        #|import {a as b,
        #|  c} from "x.soy";
        #|{template .t}
        #|import {x}
        #|{/template}
      ),
    ),
    content=(
      #|1|[keyword import] [punctuation {][variable+declaration foo][punctuation }] [keyword from] [string 'bar.soy'][punctuation ;]
      #|2|[keyword import] [punctuation {][variable a] [keyword as] [variable+declaration b][punctuation ,]
      #|3|  [variable+declaration c][punctuation }] [keyword from] [string "x.soy"][punctuation ;]
      #|4|[keyword {template] [variable+declaration .t][keyword }]
      #|5|import [keyword {x}]
      #|6|[keyword {/template}]
      #|
    ),
  )
}

///|
/// Comments inside an import, as in CodeMirror: an apostrophe in one opens
/// no string, a `;` in one ends nothing, and the next line is template
/// text again.
test "soy import comments" {
  inspect(
    show(
      (
        #|import { /* don't */ foo } from 'bar.soy';
        #|{template .a}<b>{/template}
        #|import {
        #|  // foo; bar
        #|  baz /* across
        #|  lines; */ } from 'x.soy';
        #|{template .b}<b>{/template}
      ),
    ),
    content=(
      #|1|[keyword import] [punctuation {] [comment /* don't */] [variable+declaration foo] [punctuation }] [keyword from] [string 'bar.soy'][punctuation ;]
      #|2|[keyword {template] [variable+declaration .a][keyword }][punctuation <][tag b][punctuation >][keyword {/template}]
      #|3|[keyword import] [punctuation {]
      #|4|  [comment // foo; bar]
      #|5|  [variable+declaration baz] [comment /* across]
      #|6|[comment   lines; */] [punctuation }] [keyword from] [string 'x.soy'][punctuation ;]
      #|7|[keyword {template] [variable+declaration .b][keyword }][punctuation <][tag b][punctuation >][keyword {/template}]
      #|
    ),
  )
}

///|
/// An import's string honours backslash escapes, and the next line is
/// template text again.
test "soy import string escapes" {
  inspect(
    show(
      (
        #|import {foo} from 'a\'b.soy';
        #|{template .a}<b>{/template}
      ),
    ),
    content=(
      #|1|[keyword import] [punctuation {][variable+declaration foo][punctuation }] [keyword from] [string 'a\'b.soy'][punctuation ;]
      #|2|[keyword {template] [variable+declaration .a][keyword }][punctuation <][tag b][punctuation >][keyword {/template}]
      #|
    ),
  )
}

///|
/// After a parameter's `=`, a `:` in its default value starts no type, as
/// in CodeMirror, where `=` leaves the type for good; the next declaration
/// has its type again.
test "soy parameter default values" {
  inspect(
    show(
      (
        #|{@param x: bool = $a ? true : false}
        #|{@param y: string = $a ? $b.c : $d.e}
        #|{@param z: int = $a ? f(1) : g(2)}
        #|{@param r: [a: int] = record(a: true)}
        #|{@param s: string|int}
      ),
    ),
    content=(
      #|1|[keyword {@param] [variable+declaration x][punctuation :] [type bool] [operator =] [variable $a] [operator ?] [variable+builtin+readonly true] [punctuation :] [variable+builtin+readonly false][keyword }]
      #|2|[keyword {@param] [variable+declaration y][punctuation :] [type string] [operator =] [variable $a] [operator ?] [variable $b][punctuation .][property c] [punctuation :] [variable $d][punctuation .][property e][keyword }]
      #|3|[keyword {@param] [variable+declaration z][punctuation :] [type int] [operator =] [variable $a] [operator ?] [function f][punctuation (][number 1][punctuation )] [punctuation :] [function g][punctuation (][number 2][punctuation )][keyword }]
      #|4|[keyword {@param] [variable+declaration r][punctuation :] [punctuation [][property a][punctuation :] [type int][punctuation ]] [operator =] [keyword record][punctuation (][variable a][punctuation :] [variable+builtin+readonly true][punctuation )][keyword }]
      #|5|[keyword {@param] [variable+declaration s][punctuation :] [type string][operator |][type int][keyword }]
      #|
    ),
  )
}
