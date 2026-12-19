///|
fn show(source : String) -> String {
  @syntax.render(source, @solr.mode().tokenizer().tokenize(source)[:])
}

///|
test "queries" {
  inspect(
    show(
      (
        #|title:"foo \"bar\"" AND (body:baz~2 OR -excluded) +required
        #|price:[10 TO *] && name:/jo[hn]+/ || date:{* TO NOW} 1.5^3
        #|*:* NOT te?t* path:a\:b
        #|"phrase spanning
        #|two lines"~3 done
      ),
    ),
    content=(
      #|1|[property title][punctuation :][string "foo ][escape \"][string bar][escape \"][string "] [operator AND] [punctuation (][property body][punctuation :][string baz][operator ~][number 2] [operator OR] [operator -][string excluded][punctuation )] [operator +][string required]
      #|2|[property price][punctuation :[][number 10] [operator TO] [operator *][punctuation ]] [operator &&] [property name][punctuation :][regexp /jo[hn]+/] [operator ||] [property date][punctuation :{][operator *] [operator TO] [string NOW][punctuation }] [number 1.5][operator ^][number 3]
      #|3|[operator *][punctuation :][operator *] [operator NOT] [string te?t*] [property path][punctuation :][string a][escape \:][string b]
      #|4|[string "phrase spanning]
      #|5|[string two lines"][operator ~][number 3] [string done]
      #|
    ),
  )
}

///|
test "review: an escaped astral character in a phrase" {
  inspect(
    show(
      (
        #|title:"\😀" AND body:x
        #|y
      ),
    ),
    content=(
      #|1|[property title][punctuation :][string "][escape \😀][string "] [operator AND] [property body][punctuation :][string x]
      #|2|[string y]
      #|
    ),
  )
}
