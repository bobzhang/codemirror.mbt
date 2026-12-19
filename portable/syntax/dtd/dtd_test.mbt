///|
fn show(source : String) -> String {
  @syntax.render(source, @dtd.mode().tokenizer().tokenize(source)[:])
}

///|
test "declarations" {
  inspect(
    show(
      (
        #|<?xml version="1.0"?>
        #|<!-- a
        #|     comment -->
        #|<!DOCTYPE note [
        #|<!ELEMENT note (to,from,heading?,body+)>
        #|<!ELEMENT br EMPTY>
        #|<!ELEMENT p (#PCDATA|em)*>
        #|<!ATTLIST note
        #|  id    ID                #REQUIRED
        #|  kind  (memo|letter)     "memo"
        #|  lang  CDATA   #FIXED    "en">
        #|<!ENTITY % ent "value &amp; %other;">
        #|<!ENTITY logo SYSTEM "logo.png" NDATA png>
        #|%ent;
        #|]>
      ),
    ),
    content=(
      #|1|[meta <?xml version="1.0"?>]
      #|2|[comment <!-- a]
      #|3|[comment      comment -->]
      #|4|[keyword <!DOCTYPE] [tag note] [punctuation []
      #|5|[keyword <!ELEMENT] [tag+declaration note] [punctuation (][tag to][punctuation ,][tag from][punctuation ,][tag heading][operator ?][punctuation ,][tag body][operator +][punctuation )>]
      #|6|[keyword <!ELEMENT] [tag+declaration br] [keyword EMPTY][punctuation >]
      #|7|[keyword <!ELEMENT] [tag+declaration p] [punctuation (][keyword #PCDATA][operator |][tag em][punctuation )][operator *][punctuation >]
      #|8|[keyword <!ATTLIST] [tag note]
      #|9|  [attribute id]    [type+builtin ID]                [keyword #REQUIRED]
      #|10|  [attribute kind]  [punctuation (][variable memo][operator |][variable letter][punctuation )]     [string "memo"]
      #|11|  [attribute lang]  [type+builtin CDATA]   [keyword #FIXED]    [string "en"][punctuation >]
      #|12|[keyword <!ENTITY] [operator %] [variable+declaration ent] [string "value ][variable &amp;][string  ][variable %other;][string "][punctuation >]
      #|13|[keyword <!ENTITY] [variable+declaration logo] [keyword SYSTEM] [string "logo.png"] [keyword NDATA] [variable png][punctuation >]
      #|14|[variable %ent;]
      #|15|[punctuation ]>]
      #|
    ),
  )
}

///|
test "review: conditional sections" {
  inspect(
    show("<![INCLUDE[ <!ELEMENT a EMPTY> ]]>"),
    content=(
      #|1|[keyword <![INCLUDE][punctuation [] [keyword <!ELEMENT] [tag+declaration a] [keyword EMPTY][punctuation >] [punctuation ]]>]
      #|
    ),
  )
}
