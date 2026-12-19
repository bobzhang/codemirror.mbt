///|
fn show(source : String, dialect~ : @mscgen.Dialect = Mscgen) -> String {
  let tokenizer = @mscgen.mode(dialect~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
let chart : String =
  #|# MscGen sample
  #|msc {
  #|  hscale = "1.5", arcgradient = "8";
  #|  a [label="Client"], b [label="Server \"x\"",
  #|    textcolor="red"];
  #|  a => b [label="request()"]; // line comment
  #|  b >> a, a -x b, b x- a, a <<=>> b;
  #|  --- [label="separator"];
  #|  /* block
  #|     comment */
  #|  ...;
  #|  a abox b [label="action"];
  #|}

///|
test "mscgen" {
  inspect(
    show(chart),
    content=(
      #|1|[comment # MscGen sample]
      #|2|[keyword msc] [punctuation {]
      #|3|  [property hscale] [operator =] [string "1.5"][punctuation ,] [property arcgradient] [operator =] [string "8"][punctuation ;]
      #|4|  [variable a] [punctuation [][attribute label][operator =][string "Client"][punctuation ],] [variable b] [punctuation [][attribute label][operator =][string "Server ][escape \"][string x][escape \"][string "][punctuation ,]
      #|5|    [attribute textcolor][operator =][string "red"][punctuation ];]
      #|6|  [variable a] [operator =>] [variable b] [punctuation [][attribute label][operator =][string "request()"][punctuation ];] [comment // line comment]
      #|7|  [variable b] [operator >>] [variable a][punctuation ,] [variable a] [operator -x] [variable b][punctuation ,] [variable b] [operator x-] [variable a][punctuation ,] [variable a] [operator <<=>>] [variable b][punctuation ;]
      #|8|  [operator ---] [punctuation [][attribute label][operator =][string "separator"][punctuation ];]
      #|9|  [comment /* block]
      #|10|[comment      comment */]
      #|11|  [operator ...][punctuation ;]
      #|12|  [variable a] [keyword abox] [variable b] [punctuation [][attribute label][operator =][string "action"][punctuation ];]
      #|13|[punctuation }]
      #|
    ),
  )
}

///|
test "xu inline expressions" {
  inspect(
    show(
      (
        #|xu {
        #|  wordwraparcs=on;
        #|  a alt b [label="ok", title="t"] {
        #|    a => b;
        #|  };
        #|}
      ),
      dialect=Xu,
    ),
    content=(
      #|1|[keyword xu] [punctuation {]
      #|2|  [property wordwraparcs][operator =][variable+builtin+readonly on][punctuation ;]
      #|3|  [variable a] [keyword alt] [variable b] [punctuation [][attribute label][operator =][string "ok"][punctuation ,] [attribute title][operator =][string "t"][punctuation ]] [punctuation {]
      #|4|    [variable a] [operator =>] [variable b][punctuation ;]
      #|5|  [punctuation };]
      #|6|[punctuation }]
      #|
    ),
  )
}

///|
test "msgenny labels" {
  inspect(
    show(
      (
        #|a, b : "Bee";
        #|a => b : request: data, b >> a : "reply";
        #|a loop b : forever {
        #|  a -> * : broadcast;
        #|};
      ),
      dialect=Msgenny,
    ),
    content=(
      #|1|[variable a][punctuation ,] [variable b] [punctuation :] [string "Bee"][punctuation ;]
      #|2|[variable a] [operator =>] [variable b] [punctuation :] [string request: data][punctuation ,] [variable b] [operator >>] [variable a] [punctuation :] [string "reply"][punctuation ;]
      #|3|[variable a] [keyword loop] [variable b] [punctuation :] [string forever] [punctuation {]
      #|4|  [variable a] [operator ->] [operator *] [punctuation :] [string broadcast][punctuation ;]
      #|5|[punctuation };]
      #|
    ),
  )
}

///|
test "review: comments end a MsGenny label" {
  inspect(
    show(
      (
        #|a => b : hello /* note
        #|end */ a -> b : hi // c
        #|a -> b : x # c
      ),
      dialect=Msgenny,
    ),
    content=(
      #|1|[variable a] [operator =>] [variable b] [punctuation :] [string hello] [comment /* note]
      #|2|[comment end */] [variable a] [operator ->] [variable b] [punctuation :] [string hi] [comment // c]
      #|3|[variable a] [operator ->] [variable b] [punctuation :] [string x] [comment # c]
      #|
    ),
  )
}
