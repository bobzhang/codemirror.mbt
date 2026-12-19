///|
fn show(source : String) -> String {
  @syntax.render(source, @pig.mode().tokenizer().tokenize(source)[:])
}

///|
test "statements, schemas and functions" {
  inspect(
    show(
      (
        #|-- Word count
        #|REGISTER 'udfs.jar';
        #|%default INPUT '/data/in'
        #|DEFINE Tokenize com.example.Tokenize('\t');
        #|raw = load '$INPUT' using PigStorage('\t') as (line:chararray, n:long, w:map[]);
        #|words = FOREACH raw GENERATE FLATTEN(TOKENIZE(line)) AS word, n * 2.5e1 AS score;
        #|good = filter words by word matches '\\w+' and score >= 10L or word is null;
        #|grouped = GROUP good BY word PARALLEL 4;
        #|counts = foreach grouped generate group, COUNT(good) as cnt, MyUdf($0), good::score;
        #|top = ORDER counts BY cnt DESC; x = LIMIT top 10;
        #|flag = FOREACH x GENERATE (cnt > 5 ? true : false), sum;
        #|STORE x INTO "out" USING JsonStorage;
      ),
    ),
    content=(
      #|1|[comment -- Word count]
      #|2|[keyword REGISTER] [string 'udfs.jar'][punctuation ;]
      #|3|[meta %default] [variable+declaration INPUT] [string '/data/in']
      #|4|[keyword DEFINE] [function+declaration Tokenize] [variable com][punctuation .][variable example][punctuation .][function Tokenize][punctuation (][string '][escape \t][string '][punctuation );]
      #|5|[variable+declaration raw] [operator =] [keyword load] [string '][variable $INPUT][string '] [keyword using] [function+builtin PigStorage][punctuation (][string '][escape \t][string '][punctuation )] [keyword as] [punctuation (][variable line][operator :][type+builtin chararray][punctuation ,] [variable n][operator :][type+builtin long][punctuation ,] [variable w][operator :][type+builtin map][punctuation []);]
      #|6|[variable+declaration words] [operator =] [keyword FOREACH] [variable raw] [keyword GENERATE] [keyword FLATTEN][punctuation (][function+builtin TOKENIZE][punctuation (][variable line][punctuation ))] [keyword AS] [variable word][punctuation ,] [variable n] [operator *] [number 2.5e1] [keyword AS] [variable score][punctuation ;]
      #|7|[variable+declaration good] [operator =] [keyword filter] [variable words] [keyword by] [variable word] [keyword matches] [string '][escape \\][string w+'] [keyword and] [variable score] [operator >=] [number 10L] [keyword or] [variable word] [keyword is] [variable+builtin+readonly null][punctuation ;]
      #|8|[variable+declaration grouped] [operator =] [keyword GROUP] [variable good] [keyword BY] [variable word] [keyword PARALLEL] [number 4][punctuation ;]
      #|9|[variable+declaration counts] [operator =] [keyword foreach] [variable grouped] [keyword generate] [keyword group][punctuation ,] [function+builtin COUNT][punctuation (][variable good][punctuation )] [keyword as] [variable cnt][punctuation ,] [function MyUdf][punctuation (][variable $0][punctuation ),] [variable good][operator ::][variable score][punctuation ;]
      #|10|[variable+declaration top] [operator =] [keyword ORDER] [variable counts] [keyword BY] [variable cnt] [keyword DESC][punctuation ;] [variable+declaration x] [operator =] [keyword LIMIT] [variable top] [number 10][punctuation ;]
      #|11|[variable+declaration flag] [operator =] [keyword FOREACH] [variable x] [keyword GENERATE] [punctuation (][variable cnt] [operator >] [number 5] [operator ?] [variable+builtin+readonly true] [operator :] [variable+builtin+readonly false][punctuation ),] [variable sum][punctuation ;]
      #|12|[keyword STORE] [variable x] [keyword INTO] [string "out"] [keyword USING] [function+builtin JsonStorage][punctuation ;]
      #|
    ),
  )
}

///|
test "block comments span lines" {
  inspect(
    show(
      (
        #|/* A comment
        #|   over lines */ A = LOAD 'x';
        #|B = /* inline */ DISTINCT A;
        #|/* unclosed
        #|DUMP B;
      ),
    ),
    content=(
      #|1|[comment /* A comment]
      #|2|[comment    over lines */] [variable+declaration A] [operator =] [keyword LOAD] [string 'x'][punctuation ;]
      #|3|[variable+declaration B] [operator =] [comment /* inline */] [keyword DISTINCT] [variable A][punctuation ;]
      #|4|[comment /* unclosed]
      #|5|[comment DUMP B;]
      #|
    ),
  )
}
