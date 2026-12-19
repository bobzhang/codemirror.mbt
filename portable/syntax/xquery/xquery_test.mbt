///|
fn show(source : String) -> String {
  @syntax.render(source, @xquery.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|xquery version "3.1";
        #|(: a (: nested :)
        #|   comment :)
        #|declare namespace ex = "http://example.com/ns";
        #|declare variable $limit as xs:integer := 10;
        #|declare %public function local:greet($name as xs:string) as xs:string {
        #|  concat("Hello, ", $name, "!")
        #|};
        #|for $b at $i in doc("books.xml")//book[@available = 'it''s']
        #|let $p := xs:decimal($b/price)
        #|where $p > 1.5e1 and not(empty($b/child::title))
        #|return
        #|  <result id="{ $b/@id }" n="a{{b}}&amp;">{ local:greet(string($b/title)) }
        #|    text &lt; <![CDATA[ raw ]]> <!-- note -->
        #|    <empty/>
        #|  </result>,
        #|map { "a": 1, "b": [1, 2, 3] }
      ),
    ),
    content=(
      #|1|[keyword xquery] [keyword version] [string "3.1"][punctuation ;]
      #|2|[comment (: a (: nested :)]
      #|3|[comment    comment :)]
      #|4|[keyword declare] [keyword namespace] [meta+declaration ex] [operator =] [string "http://example.com/ns"][punctuation ;]
      #|5|[keyword declare] [keyword variable] [variable+declaration $limit] [keyword as] [type+builtin xs:integer] [operator :=] [number 10][punctuation ;]
      #|6|[keyword declare] [meta %public] [keyword function] [function+declaration local:greet][punctuation (][variable+declaration $name] [keyword as] [type+builtin xs:string][punctuation )] [keyword as] [type+builtin xs:string] [punctuation {]
      #|7|  [function+builtin concat][punctuation (][string "Hello, "][punctuation ,] [variable $name][punctuation ,] [string "!"][punctuation )]
      #|8|[punctuation };]
      #|9|[keyword for] [variable+declaration $b] [keyword at] [variable+declaration $i] [keyword in] [function+builtin doc][punctuation (][string "books.xml"][punctuation )][operator //][variable book][punctuation [][attribute @available] [operator =] [string 'it][escape ''][string s'][punctuation ]]
      #|10|[keyword let] [variable+declaration $p] [operator :=] [type+builtin xs:decimal][punctuation (][variable $b][operator /][variable price][punctuation )]
      #|11|[keyword where] [variable $p] [operator >] [number 1.5e1] [keyword and] [function+builtin not][punctuation (][function+builtin empty][punctuation (][variable $b][operator /][keyword child][punctuation ::][variable title][punctuation ))]
      #|12|[keyword return]
      #|13|  [tag <result] [attribute id][punctuation =][string "][punctuation {] [variable $b][operator /][attribute @id] [punctuation }][string "] [attribute n][punctuation =][string "a][escape {{][string b][escape }}&amp;][string "][tag >][punctuation {] [function local:greet][punctuation (][function+builtin string][punctuation (][variable $b][operator /][variable title][punctuation ))] [punctuation }]
      #|14|    text [escape &lt;] [string <![CDATA[ raw ]]>] [comment <!-- note -->]
      #|15|    [tag <empty/>]
      #|16|  [tag </result>][punctuation ,]
      #|17|[keyword map] [punctuation {] [string "a"][operator :] [number 1][punctuation ,] [string "b"][operator :] [punctuation [][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation ]] [punctuation }]
      #|
    ),
  )
}

///|
test "calls in path steps" {
  let out = show(
    (
      #|$b/string(), $b/local:format(.), //item/count(), $b/name
    ),
  )
  assert_true(out.contains("[function+builtin string]"))
  assert_true(out.contains("[function local:format]"))
  assert_true(out.contains("[function+builtin count]"))
  assert_true(out.contains("[variable name]"))
}
