///|
/// Every name the registry accepted before languages described themselves,
/// grouped by the language it meant, first the language's own name.
let before_descriptors : Array[Array[String]] = [
  ["moonbit", "mbt"],
  ["markdown", "md"],
  ["gfm"],
  ["mathematica", "nb", "wl", "wls"],
  ["octave", "matlab"],
  ["modelica", "mo"],
  ["yacas", "ys"],
  ["oz"],
  ["smalltalk", "st"],
  ["ecl"],
  ["fcl"],
  ["mirc", "mrc"],
  ["nsis", "nsi", "nsh"],
  ["spreadsheet"],
  ["xquery", "xq", "xqy"],
  ["asn1", "asn.1"],
  ["dtd"],
  ["ebnf"],
  ["pegjs", "peggy"],
  ["idl"],
  ["webidl", "web-idl"],
  ["ttcn", "ttcn3", "ttcnpp"],
  ["ttcn-cfg"],
  ["mscgen", "msc"],
  ["xu"],
  ["msgenny"],
  ["tiddlywiki"],
  ["tiki", "tikiwiki"],
  ["haskell", "hs"],
  ["haskell-literate", "lhs"],
  ["elm"],
  ["ocaml", "mllike", "ml"],
  ["fsharp", "f#"],
  ["sml"],
  ["erlang", "erl"],
  ["clojure", "clj", "cljs", "cljc", "edn"],
  ["scheme", "scm"],
  ["commonlisp", "common-lisp", "lisp", "cl"],
  ["julia", "jl"],
  ["r", "rscript"],
  ["apl"],
  ["brainfuck", "bf"],
  ["forth", "4th", "fth"],
  ["factor"],
  ["gas"],
  ["z80"],
  ["ez80"],
  ["wast", "wat"],
  ["mumps", "m"],
  ["cobol", "cbl", "cob"],
  ["eiffel", "e"],
  ["dylan", "dyl"],
  ["sas"],
  ["rst", "restructuredtext"],
  ["stex", "latex", "tex"],
  ["textile"],
  ["troff", "man", "groff"],
  ["mbox"],
  ["asciiarmor", "pgp"],
  ["sass"],
  ["stylus", "styl"],
  ["coffeescript", "coffee", "coffee-script"],
  ["livescript", "ls"],
  ["d"],
  ["pascal"],
  ["fortran", "f90", "f95"],
  ["verilog", "v"],
  ["systemverilog", "sv"],
  ["vhdl", "vhd"],
  ["crystal", "cr"],
  ["groovy"],
  ["haxe", "hx"],
  ["hxml"],
  ["protobuf", "proto"],
  ["powershell", "ps1", "pwsh"],
  ["vb", "vb.net", "vbnet"],
  ["vbscript", "vbs"],
  ["nginx"],
  ["cmake"],
  ["http"],
  ["puppet", "pp"],
  ["rpm", "rpm-spec", "spec"],
  ["rpm-changes"],
  ["sieve", "siv"],
  ["asterisk"],
  ["tcl"],
  ["gherkin", "feature"],
  ["ntriples", "n-triples", "nt"],
  ["turtle", "ttl"],
  ["sparql", "rq"],
  ["cypher", "cyp"],
  ["pig"],
  ["q"],
  ["solr"],
  ["clike", "c", "h"],
  ["cpp", "c++", "cc", "cxx", "hpp"],
  ["java"],
  ["csharp", "c#", "cs"],
  ["kotlin", "kt"],
  ["scala"],
  ["objective-c", "objc"],
  ["objective-c++", "objcpp"],
  ["dart"],
  ["glsl"],
  ["nesc"],
  ["squirrel"],
  ["ceylon"],
  ["rust", "rs"],
  ["go", "golang"],
  ["swift"],
  ["python", "py", "python3", "py3"],
  ["shell", "sh", "bash", "zsh"],
  ["lua"],
  ["ruby", "rb"],
  ["perl", "pl", "pm"],
  ["php"],
  ["yaml", "yml"],
  ["toml"],
  ["xml", "xsl", "xslt", "xsd", "svg", "rss", "plist"],
  ["html", "htm", "xhtml"],
  ["dockerfile", "docker"],
  ["diff", "patch"],
  ["properties", "ini"],
  ["sql"],
  ["mysql"],
  ["mariadb"],
  ["sqlite"],
  ["postgres", "postgresql", "pgsql"],
  ["mssql", "tsql"],
  ["plsql"],
  ["hive"],
  ["cassandra", "cql"],
  ["gql"],
  ["greenplum"],
  ["sparksql"],
  ["esper"],
  ["trino"],
  ["css"],
  ["scss"],
  ["less"],
  ["javascript", "js", "mjs", "cjs", "ecmascript", "node"],
  ["typescript", "ts", "mts", "cts"],
  ["json"],
  ["jsonld", "json-ld"],
  ["jsx"],
  ["tsx"],
]

///|
test "every name resolves to the language it meant before" {
  let expected = []
  for group in before_descriptors {
    guard @languages.tokenizer(group[0]) is Some(first) else {
      fail("\{group[0]} no longer resolves")
    }
    for name in group {
      expected.push(name)
      guard @languages.tokenizer(name) is Some(t) else {
        fail("\{name} no longer resolves")
      }
      assert_eq(t.name, first.name)
    }
  }
  let names = @languages.names()
  names.sort()
  expected.sort()
  assert_eq(names, expected)
}

///|
test "a host registry embeds only the languages it lists" {
  let registry = @syntax.Registry::new(
    [..@moonbit.languages(), ..@markdown.languages()],
  )
  let source =
    #|// language = markdown
    #|let doc =
    #|  #|*kept*
    #|  #|```python
    #|  #|x = 1
    #|  #|```
    #|// language = python
    #|let code = #|x = 1
  guard registry.tokenizer("moonbit") is Some(tokenizer) else {
    fail("no moonbit")
  }
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[comment // language = markdown]
      #|2|[keyword let] [variable+declaration doc] [operator =]
      #|3|  [string #|][emphasis *kept*]
      #|4|  [string #|][meta ```python]
      #|5|  [string #|x = 1]
      #|6|  [string #|][meta ```]
      #|7|[comment // language = python]
      #|8|[keyword let] [variable+declaration code] [operator =] [string #|x = 1]
      #|
    ),
  )
  inspect(registry.tokenizer("python") is None, content="true")
}
