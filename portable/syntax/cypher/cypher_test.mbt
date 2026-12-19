///|
fn show(source : String) -> String {
  @syntax.render(source, @cypher.mode().tokenizer().tokenize(source)[:])
}

///|
test "patterns, maps and functions" {
  inspect(
    show(
      (
        #|// Cypher sample
        #|MATCH (p:Person {name: 'Alice'})-[:KNOWS*1..3]->(f:Person:Admin|Owner)
        #|WHERE f.age > 30 AND NOT f.name STARTS WITH "B\n" AND f:Admin
        #|WITH p, collect(f) AS friends, count(*) AS n
        #|optional match (p)-[r:LIKES]->(m:`Movie Title`)
        #|RETURN p.name, size(friends), avg(m.rating) AS rating, p {.name, .age}
        #|ORDER BY rating DESC SKIP 0 LIMIT 10;
        #|CREATE (n:Node {id: 0x1F, score: 1.5e3, tags: ['a', 'b'], ok: true, none: null});
        #|MERGE (a)-[:REL]->(b) ON CREATE SET a.created = timestamp(), a += $props;
        #|CALL db.labels() YIELD label RETURN label;
        #|RETURN [x IN range(0, 10) WHERE x % 2 = 0 | x ^ 2] AS evens, all(y IN $list WHERE y <> 0);
        #|RETURN CASE WHEN a.end IS NULL THEN -1 ELSE .5 END
      ),
    ),
    content=(
      #|1|[comment // Cypher sample]
      #|2|[keyword MATCH] [punctuation (][variable p][punctuation :][type Person] [punctuation {][property name][punctuation :] [string 'Alice'][punctuation })][operator -][punctuation [:][type KNOWS][operator *][number 1][operator ..][number 3][punctuation ]][operator ->][punctuation (][variable f][punctuation :][type Person][punctuation :][type Admin][operator |][type Owner][punctuation )]
      #|3|[keyword WHERE] [variable f][punctuation .][property age] [operator >] [number 30] [keyword AND] [keyword NOT] [variable f][punctuation .][property name] [keyword STARTS] [keyword WITH] [string "B][escape \n][string "] [keyword AND] [variable f][punctuation :][type Admin]
      #|4|[keyword WITH] [variable p][punctuation ,] [function+builtin collect][punctuation (][variable f][punctuation )] [keyword AS] [variable friends][punctuation ,] [function+builtin count][punctuation (][operator *][punctuation )] [keyword AS] [variable n]
      #|5|[keyword optional] [keyword match] [punctuation (][variable p][punctuation )][operator -][punctuation [][variable r][punctuation :][type LIKES][punctuation ]][operator ->][punctuation (][variable m][punctuation :][type `Movie Title`][punctuation )]
      #|6|[keyword RETURN] [variable p][punctuation .][property name][punctuation ,] [function+builtin size][punctuation (][variable friends][punctuation ),] [function+builtin avg][punctuation (][variable m][punctuation .][property rating][punctuation )] [keyword AS] [variable rating][punctuation ,] [variable p] [punctuation {.][property name][punctuation ,] [punctuation .][property age][punctuation }]
      #|7|[keyword ORDER] [keyword BY] [variable rating] [keyword DESC] [keyword SKIP] [number 0] [keyword LIMIT] [number 10][punctuation ;]
      #|8|[keyword CREATE] [punctuation (][variable n][punctuation :][type Node] [punctuation {][property id][punctuation :] [number 0x1F][punctuation ,] [property score][punctuation :] [number 1.5e3][punctuation ,] [property tags][punctuation :] [punctuation [][string 'a'][punctuation ,] [string 'b'][punctuation ],] [property ok][punctuation :] [keyword true][punctuation ,] [property none][punctuation :] [keyword null][punctuation });]
      #|9|[keyword MERGE] [punctuation (][variable a][punctuation )][operator -][punctuation [:][type REL][punctuation ]][operator ->][punctuation (][variable b][punctuation )] [keyword ON] [keyword CREATE] [keyword SET] [variable a][punctuation .][property created] [operator =] [function+builtin timestamp][punctuation (),] [variable a] [operator +=] [variable $props][punctuation ;]
      #|10|[keyword CALL] [variable db][punctuation .][function labels][punctuation ()] [keyword YIELD] [variable label] [keyword RETURN] [variable label][punctuation ;]
      #|11|[keyword RETURN] [punctuation [][variable x] [keyword IN] [function+builtin range][punctuation (][number 0][punctuation ,] [number 10][punctuation )] [keyword WHERE] [variable x] [operator %] [number 2] [operator =] [number 0] [operator |] [variable x] [operator ^] [number 2][punctuation ]] [keyword AS] [variable evens][punctuation ,] [function+builtin all][punctuation (][variable y] [keyword IN] [variable $list] [keyword WHERE] [variable y] [operator <>] [number 0][punctuation );]
      #|12|[keyword RETURN] [keyword CASE] [keyword WHEN] [variable a][punctuation .][property end] [keyword IS] [keyword NULL] [keyword THEN] [operator -][number 1] [keyword ELSE] [number .5] [keyword END]
      #|
    ),
  )
}

///|
test "comments, strings and maps span lines" {
  inspect(
    show(
      (
        #|/* block
        #|   comment */ MATCH (n)
        #|CREATE (n:Person {
        #|  name: 'Alice',
        #|  bio: "first line
        #|second line"
        #|}) /* inline */ RETURN n /* open
        #|*/
      ),
    ),
    content=(
      #|1|[comment /* block]
      #|2|[comment    comment */] [keyword MATCH] [punctuation (][variable n][punctuation )]
      #|3|[keyword CREATE] [punctuation (][variable n][punctuation :][type Person] [punctuation {]
      #|4|  [property name][punctuation :] [string 'Alice'][punctuation ,]
      #|5|  [property bio][punctuation :] [string "first line]
      #|6|[string second line"]
      #|7|[punctuation })] [comment /* inline */] [keyword RETURN] [variable n] [comment /* open]
      #|8|[comment */]
      #|
    ),
  )
}
