///|
fn show(source : String) -> String {
  @syntax.render(source, @ebnf.mode().tokenizer().tokenize(source)[:])
}

///|
test "notations" {
  inspect(
    show(
      (
        #|(* ISO 14977,
        #|   spanning lines *)
        #|letter = "A" | 'B' | [a-z\]] ;
        #|digits ::= [0-9]+ , { "_" } ;
        #|rule := 3 * term - "x" . // trailing
        #|%token NAME
        #|%%
        #|expr : expr '+' term { $$ = $1 + $3; }
        #|     | <<rule>> ;
        #|return x
      ),
    ),
    content=(
      #|1|[comment (* ISO 14977,]
      #|2|[comment    spanning lines *)]
      #|3|[variable+declaration letter] [operator =] [string "A"] [operator |] [string 'B'] [operator |] [punctuation [][regexp a-z][escape \]][punctuation ]] [punctuation ;]
      #|4|[variable+declaration digits] [operator ::=] [punctuation [][regexp 0-9][punctuation ]][operator +] [operator ,] [punctuation {] [string "_"] [punctuation }] [punctuation ;]
      #|5|[variable+declaration rule] [operator :=] [number 3] [operator *] [variable term] [operator -] [string "x"] [punctuation .] [comment // trailing]
      #|6|[keyword %token] [variable NAME]
      #|7|[meta %%]
      #|8|[variable+declaration expr] [operator :] [variable expr] [string '+'] [variable term] [punctuation {] [variable+builtin $$] [operator =] [variable+builtin $1] [operator +] [variable+builtin $3][punctuation ;] [punctuation }]
      #|9|     [operator |] [variable+builtin <<rule>>] [punctuation ;]
      #|10|[keyword return] [variable x]
      #|
    ),
  )
}

///|
test "review: `(*)` and `/*/` do not close themselves" {
  inspect(
    show(
      (
        #|(*)
        #|still a comment *) a = b ;
        #|/*/
        #|still a comment */ c = d ;
      ),
    ),
    content=(
      #|1|[comment (*)]
      #|2|[comment still a comment *)] [variable+declaration a] [operator =] [variable b] [punctuation ;]
      #|3|[comment /*/]
      #|4|[comment still a comment */] [variable+declaration c] [operator =] [variable d] [punctuation ;]
      #|
    ),
  )
}
