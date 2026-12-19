///|
fn show(source : String) -> String {
  @syntax.render(source, @tiddlywiki.mode().tokenizer().tokenize(source)[:])
}

///|
test "blocks and inline markup" {
  inspect(
    show(
      (
        #|! Header
        #|* list item with ''bold''
        #|#* nested
        #|; term
        #|: description
        #|> quote
        #||!Name|!Value|
        #||a|b|
        #|----
        #|<<<
        #|quoted block
        #|<<<
        #|{{{
        #|code ''block''
        #|}}}
        #|Some ''bold'' and //italic// and __under__ and --strike-- and -- dash.
        #|A [[link|Target]] and http://example.com/x. and WikiWord, ~NoLink, @space &amp;.
        #|/% hidden
        #|   %/ {{{inline}}} <<tag foo "bar baz">> <<slider
        #|  chk [[Some Tiddler]]>> ''open
        #|bold'' {{{open
        #|code}}}
      ),
    ),
    content=(
      #|1|[heading ! Header]
      #|2|[punctuation *] list item with [strong ''bold'']
      #|3|[punctuation #*] nested
      #|4|[punctuation ;] term
      #|5|[punctuation :] description
      #|6|[quote > quote]
      #|7|[punctuation |][heading !Name][punctuation |][heading !Value][punctuation |]
      #|8|[punctuation |]a[punctuation |]b[punctuation |]
      #|9|[punctuation ----]
      #|10|[quote <<<]
      #|11|quoted block
      #|12|[quote <<<]
      #|13|[meta {{{]
      #|14|[string code ''block'']
      #|15|[meta }}}]
      #|16|Some [strong ''bold''] and [emphasis //italic//] and [emphasis __under__] and [deleted --strike--] and -- dash.
      #|17|A [link [[link|Target]]] and [link http://example.com/x]. and [link WikiWord], [escape ~]NoLink, [link @space] [escape &amp;].
      #|18|[comment /% hidden]
      #|19|[comment    %/] [string {{{inline}}}] [punctuation <<][function tag] foo [string "bar baz"][punctuation >>] [punctuation <<][function slider]
      #|20|  chk [string [[Some Tiddler]]][punctuation >>] [strong ''open]
      #|21|[strong bold''] [string {{{open]
      #|22|[string code}}}]
      #|
    ),
  )
}

///|
test "review: a trailing `--` or `---` opens no strikethrough" {
  inspect(
    show(
      (
        #|foo --
        #|next line
        #|---
        #|next line --a--
      ),
    ),
    content=(
      #|1|foo --
      #|2|next line
      #|3|---
      #|4|next line [deleted --a--]
      #|
    ),
  )
}
