///|
fn show(source : String) -> String {
  @syntax.render(source, @sparql.mode().tokenizer().tokenize(source)[:])
}

///|
test "queries" {
  inspect(
    show(
      (
        #|BASE <http://example.org/>
        #|PREFIX ex: <http://example.org/>
        #|prefix xsd: <http://www.w3.org/2001/XMLSchema#>
        #|# comment
        #|SELECT DISTINCT ?x (COUNT(*) AS ?n) (ex:score(?x) AS $s)
        #|FROM NAMED <http://ex.org/g>
        #|WHERE {
        #|  ?x a ex:Thing ;
        #|     ex:name "name"@en , 'other'^^xsd:string .
        #|  ?x ex:knows/ex:name|^ex:alias ?y .
        #|  ?x (ex:p|ex:q)+ ?z ; ex:list ( 1 2.5 [ ex:p ?w ] ) .
        #|  [ ex:p 1 ] ex:q _:b .
        #|  FILTER(?n > 1 && regex(str(?x), "^a", "i") || ?n < 1.5e3)
        #|  FILTER NOT EXISTS { ?x ex:hidden true }
        #|  BIND(ex:f(?x) AS ?f)
        #|  OPTIONAL { ?x ex:p $y } UNION { GRAPH ?g { ?x ?p ?o } }
        #|  VALUES (?a ?b) { (ex:one UNDEF) (<http://ex.org/two> "2") }
        #|  { SELECT ?y WHERE { ?y ex:p ?o } LIMIT 1 }
        #|}
        #|GROUP BY ?x HAVING (SUM(?n) >= 2)
        #|ORDER BY DESC(?x) LIMIT 10 OFFSET 5
      ),
    ),
    content=(
      #|1|[keyword BASE] [link <http://example.org/>]
      #|2|[keyword PREFIX] [meta ex:] [link <http://example.org/>]
      #|3|[keyword prefix] [meta xsd:] [link <http://www.w3.org/2001/XMLSchema#>]
      #|4|[comment # comment]
      #|5|[keyword SELECT] [keyword DISTINCT] [variable ?x] [punctuation (][function+builtin COUNT][punctuation (][operator *][punctuation )] [keyword AS] [variable ?n][punctuation )] [punctuation (][meta ex:][function score][punctuation (][variable ?x][punctuation )] [keyword AS] [variable $s][punctuation )]
      #|6|[keyword FROM] [keyword NAMED] [link <http://ex.org/g>]
      #|7|[keyword WHERE] [punctuation {]
      #|8|  [variable ?x] [keyword a] [meta ex:][link Thing] [punctuation ;]
      #|9|     [meta ex:][property name] [string "name"][meta @en] [punctuation ,] [string 'other'][operator ^^][meta xsd:][link string] [punctuation .]
      #|10|  [variable ?x] [meta ex:][property knows][operator /][meta ex:][property name][operator |^][meta ex:][property alias] [variable ?y] [punctuation .]
      #|11|  [variable ?x] [punctuation (][meta ex:][property p][operator |][meta ex:][property q][punctuation )][operator +] [variable ?z] [punctuation ;] [meta ex:][property list] [punctuation (] [number 1] [number 2.5] [punctuation [] [meta ex:][property p] [variable ?w] [punctuation ]] [punctuation )] [punctuation .]
      #|12|  [punctuation [] [meta ex:][property p] [number 1] [punctuation ]] [meta ex:][property q] [variable _:b] [punctuation .]
      #|13|  [keyword FILTER][punctuation (][variable ?n] [operator >] [number 1] [operator &&] [function+builtin regex][punctuation (][function+builtin str][punctuation (][variable ?x][punctuation ),] [string "^a"][punctuation ,] [string "i"][punctuation )] [operator ||] [variable ?n] [operator <] [number 1.5e3][punctuation )]
      #|14|  [keyword FILTER] [keyword NOT] [keyword EXISTS] [punctuation {] [variable ?x] [meta ex:][property hidden] [keyword true] [punctuation }]
      #|15|  [keyword BIND][punctuation (][meta ex:][function f][punctuation (][variable ?x][punctuation )] [keyword AS] [variable ?f][punctuation )]
      #|16|  [keyword OPTIONAL] [punctuation {] [variable ?x] [meta ex:][property p] [variable $y] [punctuation }] [keyword UNION] [punctuation {] [keyword GRAPH] [variable ?g] [punctuation {] [variable ?x] [variable ?p] [variable ?o] [punctuation }] [punctuation }]
      #|17|  [keyword VALUES] [punctuation (][variable ?a] [variable ?b][punctuation )] [punctuation {] [punctuation (][meta ex:][link one] [keyword UNDEF][punctuation )] [punctuation (][link <http://ex.org/two>] [string "2"][punctuation )] [punctuation }]
      #|18|  [punctuation {] [keyword SELECT] [variable ?y] [keyword WHERE] [punctuation {] [variable ?y] [meta ex:][property p] [variable ?o] [punctuation }] [keyword LIMIT] [number 1] [punctuation }]
      #|19|[punctuation }]
      #|20|[keyword GROUP] [keyword BY] [variable ?x] [keyword HAVING] [punctuation (][function+builtin SUM][punctuation (][variable ?n][punctuation )] [operator >=] [number 2][punctuation )]
      #|21|[keyword ORDER] [keyword BY] [keyword DESC][punctuation (][variable ?x][punctuation )] [keyword LIMIT] [number 10] [keyword OFFSET] [number 5]
      #|
    ),
  )
}

///|
test "updates and long strings" {
  inspect(
    show(
      (
        #|INSERT DATA {
        #|  ex:s ex:p """first
        #|second "quoted" \t
        #|""" ;
        #|    ex:q '''x''' .
        #|}
        #|DELETE { ?s ex:p ?o } WHERE { ?s ex:p ?o }
      ),
    ),
    content=(
      #|1|[keyword INSERT] [keyword DATA] [punctuation {]
      #|2|  [meta ex:][link s] [meta ex:][property p] [string """first]
      #|3|[string second "quoted" ][escape \t]
      #|4|[string """] [punctuation ;]
      #|5|    [meta ex:][property q] [string '''x'''] [punctuation .]
      #|6|[punctuation }]
      #|7|[keyword DELETE] [punctuation {] [variable ?s] [meta ex:][property p] [variable ?o] [punctuation }] [keyword WHERE] [punctuation {] [variable ?s] [meta ex:][property p] [variable ?o] [punctuation }]
      #|
    ),
  )
}
