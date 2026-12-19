///|
fn show(source : String) -> String {
  @syntax.render(source, @turtle.mode().tokenizer().tokenize(source)[:])
}

///|
test "statements, blank nodes and collections" {
  inspect(
    show(
      (
        #|@prefix ex: <http://example.org/> .
        #|@base <http://example.org/base/> .
        #|PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
        #|# comment
        #|ex:Book a ex:Thing ;
        #|  ex:title "Title"@en, 'Titre'@fr ;
        #|  ex:pages "42"^^xsd:integer ;
        #|  ex:price 12.50, -1.5e3, .5 ;
        #|  ex:ok true ;
        #|  ex:tags ( "a" [ ex:p 1 ] ex:c ) ;
        #|  <http://ex.org/rel> [ ex:p ex:Upper ; ex:q _:b1 ] .
        #|[ ex:name "anon" ] ex:knows :local, ex:esc\,aped .
        #|_:b2 ex:p ex:o.
      ),
    ),
    content=(
      #|1|[keyword @prefix] [meta ex:] [link <http://example.org/>] [punctuation .]
      #|2|[keyword @base] [link <http://example.org/base/>] [punctuation .]
      #|3|[keyword PREFIX] [meta xsd:] [link <http://www.w3.org/2001/XMLSchema#>]
      #|4|[comment # comment]
      #|5|[meta ex:][link Book] [keyword a] [meta ex:][link Thing] [punctuation ;]
      #|6|  [meta ex:][property title] [string "Title"][meta @en][punctuation ,] [string 'Titre'][meta @fr] [punctuation ;]
      #|7|  [meta ex:][property pages] [string "42"][operator ^^][meta xsd:][link integer] [punctuation ;]
      #|8|  [meta ex:][property price] [number 12.50][punctuation ,] [number -1.5e3][punctuation ,] [number .5] [punctuation ;]
      #|9|  [meta ex:][property ok] [keyword true] [punctuation ;]
      #|10|  [meta ex:][property tags] [punctuation (] [string "a"] [punctuation [] [meta ex:][property p] [number 1] [punctuation ]] [meta ex:][link c] [punctuation )] [punctuation ;]
      #|11|  [property <http://ex.org/rel>] [punctuation [] [meta ex:][property p] [meta ex:][link Upper] [punctuation ;] [meta ex:][property q] [variable _:b1] [punctuation ]] [punctuation .]
      #|12|[punctuation [] [meta ex:][property name] [string "anon"] [punctuation ]] [meta ex:][property knows] [meta :][link local][punctuation ,] [meta ex:][link esc\,aped] [punctuation .]
      #|13|[variable _:b2] [meta ex:][property p] [meta ex:][link o][punctuation .]
      #|
    ),
  )
}

///|
test "long strings span lines" {
  inspect(
    show(
      (
        #|ex:s ex:p """first "line"
        #|second \n line
        #|""" ; ex:q '''x'''' ;
        #|  ex:r '''it's
        #|y''' .
        #|ex:t ex:u "short" .
      ),
    ),
    content=(
      #|1|[meta ex:][link s] [meta ex:][property p] [string """first "line"]
      #|2|[string second ][escape \n][string  line]
      #|3|[string """] [punctuation ;] [meta ex:][property q] [string '''x''''] [punctuation ;]
      #|4|  [meta ex:][property r] [string '''it's]
      #|5|[string y'''] [punctuation .]
      #|6|[meta ex:][link t] [meta ex:][property u] [string "short"] [punctuation .]
      #|
    ),
  )
}
