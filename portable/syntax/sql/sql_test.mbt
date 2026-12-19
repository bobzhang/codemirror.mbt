///|
fn show(source : String, dialect~ : @sql.Dialect = @sql.standard) -> String {
  let tokenizer = @sql.mode(dialect~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
let sample : String =
  #|-- comment
  #|/* block /* nested */
  #|   still */ SELECT 1;
  #|CREATE TABLE t (id INTEGER PRIMARY KEY, name VARCHAR(255) NOT NULL DEFAULT 'x');
  #|INSERT INTO t VALUES ('O''Brien\n', 1.5e2, .5, 0x1F, x'1F', N'nat', "dq");
  #|SELECT u.id, COUNT(*), max(o.total) FROM users u WHERE id = @id OR id = ? OR id = :p;
  #|SELECT `quoted ``x`` table`, "ident", [bracketed] FROM t # hash
  #|SELECT 'multi
  #|line' AS s; \G
  #|SELECT E'a\'b', $1, @@global.x, _utf8'abc' FROM t; // slash

///|
test "standard SQL" {
  inspect(
    show(sample),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [keyword TABLE] [variable t] [punctuation (][variable id] [type+builtin INTEGER] [variable PRIMARY] [variable KEY][punctuation ,] [variable name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [keyword NULL] [variable DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [variable t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien][escape \n][string '][punctuation ,] [number 1.5e2][punctuation ,] [punctuation .][number 5][punctuation ,] [number 0x1F][punctuation ,] [number x'1F'][punctuation ,] [variable N][string 'nat'][punctuation ,] [string "dq"][punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (][operator *][punctuation ),] [function max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [variable users] [variable u] [keyword WHERE] [variable id] [operator =] @[variable id] [keyword OR] [variable id] [operator =] [variable ?] [keyword OR] [variable id] [operator =] [punctuation :][variable p][punctuation ;]
      #|7|[keyword SELECT] `[variable quoted] ``[variable x]`` [keyword table]`[punctuation ,] [string "ident"][punctuation ,] [punctuation [][variable bracketed][punctuation ]] [keyword FROM] [variable t] # [variable hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] \[variable G]
      #|10|[keyword SELECT] [variable E][string 'a][escape \'][string b'][punctuation ,] [variable $1][punctuation ,] @@[variable global][punctuation .][property x][punctuation ,] [variable _utf8][string 'abc'] [keyword FROM] [variable t][punctuation ;] [operator //] [variable slash]
      #|
    ),
  )
}

///|
test "dialects" {
  inspect(
    show(sample, dialect=@sql.mysql),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [keyword TABLE] [variable t] [punctuation (][variable id] [type+builtin INTEGER] [keyword PRIMARY] [keyword KEY][punctuation ,] [variable name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [keyword NULL] [keyword DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [variable t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien][escape \n][string '][punctuation ,] [number 1.5e2][punctuation ,] [number .5][punctuation ,] [number 0x1F][punctuation ,] [number x'1F'][punctuation ,] [string N'nat'][punctuation ,] [string "dq"][punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (][operator *][punctuation ),] [keyword max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [variable users] [variable u] [keyword WHERE] [variable id] [operator =] [variable @id] [keyword OR] [variable id] [operator =] [variable ?] [keyword OR] [variable id] [operator =] [punctuation :][variable p][punctuation ;]
      #|7|[keyword SELECT] [variable `quoted ``x`` table`][punctuation ,] [string "ident"][punctuation ,] [punctuation [][variable bracketed][punctuation ]] [keyword FROM] [variable t] [comment # hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] [keyword+builtin \G]
      #|10|[keyword SELECT] [variable E][string 'a][escape \'][string b'][punctuation ,] [variable $1][punctuation ,] [variable @@global.x][punctuation ,] [string _utf8'abc'] [keyword FROM] [variable t][punctuation ;] // [variable slash]
      #|
    ),
  )
  inspect(
    show(sample, dialect=@sql.postgres),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [keyword TABLE] [keyword t] [punctuation (][keyword id] [type+builtin INTEGER] [keyword PRIMARY] [keyword KEY][punctuation ,] [keyword name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [keyword NULL] [keyword DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [keyword t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien\n'][punctuation ,] [number 1.5e2][punctuation ,] [number .5][punctuation ,] [number 0x1F][punctuation ,] [number x'1F'][punctuation ,] [string N'nat'][punctuation ,] [variable "dq"][punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (][operator *][punctuation ),] [keyword max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [variable users] [variable u] [keyword WHERE] [keyword id] [operator =] [operator @][keyword id] [keyword OR] [keyword id] [operator =] [variable ?] [keyword OR] [keyword id] [operator =] [punctuation :][keyword p][punctuation ;]
      #|7|[keyword SELECT] `[variable quoted] ``[variable x]`` [keyword table]`[punctuation ,] [variable "ident"][punctuation ,] [punctuation [][variable bracketed][punctuation ]] [keyword FROM] [keyword t] [operator #] [variable hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] \[keyword G]
      #|10|[keyword SELECT] [string E'a][escape \'][string b'][punctuation ,] [variable $1][punctuation ,] [operator @@][keyword global][punctuation .][property x][punctuation ,] [string _utf8'abc'] [keyword FROM] [keyword t][punctuation ;] [operator //] [variable slash]
      #|
    ),
  )
  inspect(
    show(sample, dialect=@sql.mssql),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [type+builtin TABLE] [variable t] [punctuation (][variable id] [variable INTEGER] [keyword PRIMARY] [keyword KEY][punctuation ,] [variable name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [keyword NULL] [variable DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [variable t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien\n'][punctuation ,] [number 1.5e2][punctuation ,] [punctuation .][number 5][punctuation ,] [number 0][variable x1F][punctuation ,] [variable x][string '1F'][punctuation ,] [variable N][string 'nat'][punctuation ,] "[variable dq]"[punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (][operator *][punctuation ),] [function max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [variable users] [variable u] [keyword WHERE] [variable id] [operator =] [variable @id] [keyword OR] [variable id] [operator =] [variable ?] [keyword OR] [variable id] [operator =] [punctuation :][variable p][punctuation ;]
      #|7|[keyword SELECT] `[variable quoted] ``[variable x]`` [type+builtin table]`[punctuation ,] "[variable ident]"[punctuation ,] [variable [bracketed]] [keyword FROM] [variable t] # [variable hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] \[variable G]
      #|10|[keyword SELECT] [variable E][string 'a\'][variable b][string ', $1, @@global.x, _utf8'][variable abc][string ' FROM t; // slash]
      #|
    ),
  )
  inspect(
    show(sample, dialect=@sql.sqlite),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [keyword TABLE] [variable t] [punctuation (][variable id] [type+builtin INTEGER] [keyword PRIMARY] [keyword KEY][punctuation ,] [variable name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [keyword NULL] [keyword DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [variable t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien][escape \n][string '][punctuation ,] [number 1.5e2][punctuation ,] [number .5][punctuation ,] [number 0][variable x1F][punctuation ,] [variable x][string '1F'][punctuation ,] [variable N][string 'nat'][punctuation ,] [variable "dq"][punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (][operator *][punctuation ),] [function max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [variable users] [variable u] [keyword WHERE] [variable id] [operator =] [variable @id] [keyword OR] [variable id] [operator =] [variable ?] [keyword OR] [variable id] [operator =] [variable :p][punctuation ;]
      #|7|[keyword SELECT] [variable `quoted ``x`` table`][punctuation ,] [variable "ident"][punctuation ,] [punctuation [][variable bracketed][punctuation ]] [keyword FROM] [variable t] # [variable hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] \[variable G]
      #|10|[keyword SELECT] [variable E][string 'a][escape \'][string b'][punctuation ,] [variable $1][punctuation ,] [variable @@global.x][punctuation ,] [variable _utf8][string 'abc'] [keyword FROM] [variable t][punctuation ;] [operator //] [variable slash]
      #|
    ),
  )
  inspect(
    show(sample, dialect=@sql.cassandra),
    content=(
      #|1|[comment -- comment]
      #|2|[comment /* block /* nested */]
      #|3|[comment    still */] [keyword SELECT] [number 1][punctuation ;]
      #|4|[keyword CREATE] [keyword TABLE] [variable t] [punctuation (][variable id] [variable INTEGER] [keyword PRIMARY] [keyword KEY][punctuation ,] [variable name] [type+builtin VARCHAR][punctuation (][number 255][punctuation )] [keyword NOT] [variable NULL] [variable DEFAULT] [string 'x'][punctuation );]
      #|5|[keyword INSERT] [keyword INTO] [variable t] [keyword VALUES] [punctuation (][string 'O][escape ''][string Brien][escape \n][string '][punctuation ,] [number 1.5e2][punctuation ,] [punctuation .][number 5][punctuation ,] [number 0][variable x1F][punctuation ,] [variable x][string '1F'][punctuation ,] [variable N][string 'nat'][punctuation ,] "[variable dq]"[punctuation );]
      #|6|[keyword SELECT] [variable u][punctuation .][property id][punctuation ,] [keyword COUNT][punctuation (]*[punctuation ),] [function max][punctuation (][variable o][punctuation .][property total][punctuation )] [keyword FROM] [keyword users] [variable u] [keyword WHERE] [variable id] [operator =] @[variable id] [variable OR] [variable id] [operator =] [variable ?] [variable OR] [variable id] [operator =] [punctuation :][variable p][punctuation ;]
      #|7|[keyword SELECT] `[variable quoted] ``[variable x]`` [keyword table]`[punctuation ,] "[variable ident]"[punctuation ,] [punctuation [][variable bracketed][punctuation ]] [keyword FROM] [variable t] # [variable hash]
      #|8|[keyword SELECT] [string 'multi]
      #|9|[string line'] [keyword AS] [variable s][punctuation ;] \[variable G]
      #|10|[keyword SELECT] [variable E][string 'a][escape \'][string b'][punctuation ,] [variable $1][punctuation ,] @@[variable global][punctuation .][property x][punctuation ,] [variable _utf8][string 'abc'] [keyword FROM] [variable t][punctuation ;] [comment // slash]
      #|
    ),
  )
}

///|
test "an operator stops at a comment" {
  inspect(
    show(
      (
        #|SELECT 1+/* multi
        #|line */ 2;
        #|SELECT 1+-- note
      ),
    ),
    content=(
      #|1|[keyword SELECT] [number 1][operator +][comment /* multi]
      #|2|[comment line */] [number 2][punctuation ;]
      #|3|[keyword SELECT] [number 1][operator +][comment -- note]
      #|
    ),
  )
}

///|
test "an exponent after a bare dot is not cut" {
  inspect(
    show(
      (
        #|SELECT 1.e5
      ),
    ),
    content=(
      #|1|[keyword SELECT] [number 1][punctuation .][property e5]
      #|
    ),
  )
}

///|
test "a prefix before an identifier quote is no string" {
  inspect(
    show(
      dialect=@sql.postgres,
      (
        #|SELECT n"col", _x"unclosed
        #|SELECT 1
      ),
    ),
    content=(
      #|1|[keyword SELECT] [variable n"col"][punctuation ,] [variable _x]"[variable unclosed]
      #|2|[keyword SELECT] [number 1]
      #|
    ),
  )
}
