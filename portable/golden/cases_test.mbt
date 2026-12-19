// One snapshot per language name accepted by `@highlight.tokenize`, covering every
// mode and dialect. Run `moon test -p bobzhang/codemirror-lang/golden --update`
// only for an intended change, and review the diff of __snapshot__/.

///|
test "golden/apl" (it : @test.Test) {
  check(it, "apl", @corpus.sample_apl)
}

///|
test "golden/asciiarmor" (it : @test.Test) {
  check(it, "asciiarmor", @corpus.sample_asciiarmor)
}

///|
test "golden/asn1" (it : @test.Test) {
  check(it, "asn1", @corpus.sample_asn1)
}

///|
test "golden/asterisk" (it : @test.Test) {
  check(it, "asterisk", @corpus.sample_asterisk)
}

///|
test "golden/brainfuck" (it : @test.Test) {
  check(it, "brainfuck", @corpus.sample_brainfuck)
}

///|
test "golden/clike" (it : @test.Test) {
  check(it, "clike", @corpus.sample_clike)
}

///|
test "golden/cpp" (it : @test.Test) {
  check(it, "cpp", @corpus.sample_cpp)
}

///|
test "golden/csharp" (it : @test.Test) {
  check(it, "csharp", @corpus.sample_csharp)
}

///|
test "golden/java" (it : @test.Test) {
  check(it, "java", @corpus.sample_java)
}

///|
test "golden/kotlin" (it : @test.Test) {
  check(it, "kotlin", @corpus.sample_kotlin)
}

///|
test "golden/scala" (it : @test.Test) {
  check(it, "scala", @corpus.sample_scala)
}

///|
test "golden/dart" (it : @test.Test) {
  check(it, "dart", @corpus.sample_dart)
}

///|
test "golden/glsl" (it : @test.Test) {
  check(it, "glsl", @corpus.sample_clike)
}

///|
test "golden/nesc" (it : @test.Test) {
  check(it, "nesc", @corpus.sample_clike)
}

///|
test "golden/objective-c" (it : @test.Test) {
  check(it, "objective-c", @corpus.sample_objective_c)
}

///|
test "golden/objective-c++" (it : @test.Test) {
  check(
    it,
    "objective-c++",
    @corpus.sample_objective_c + "\n" + @corpus.sample_cpp,
  )
}

///|
test "golden/squirrel" (it : @test.Test) {
  check(it, "squirrel", @corpus.sample_clike)
}

///|
test "golden/ceylon" (it : @test.Test) {
  check(it, "ceylon", @corpus.sample_java)
}

///|
test "golden/clojure" (it : @test.Test) {
  check(it, "clojure", @corpus.sample_clojure)
}

///|
test "golden/cmake" (it : @test.Test) {
  check(it, "cmake", @corpus.sample_cmake)
}

///|
test "golden/cobol" (it : @test.Test) {
  check(it, "cobol", @corpus.sample_cobol)
}

///|
test "golden/coffeescript" (it : @test.Test) {
  check(it, "coffeescript", @corpus.sample_coffeescript)
}

///|
test "golden/commonlisp" (it : @test.Test) {
  check(it, "commonlisp", @corpus.sample_commonlisp)
}

///|
test "golden/crystal" (it : @test.Test) {
  check(it, "crystal", @corpus.sample_crystal)
}

///|
test "golden/css" (it : @test.Test) {
  check(it, "css", @corpus.sample_css)
}

///|
test "golden/scss" (it : @test.Test) {
  check(it, "scss", @corpus.sample_scss)
}

///|
test "golden/less" (it : @test.Test) {
  check(it, "less", @corpus.sample_less)
}

///|
test "golden/gss" (it : @test.Test) {
  check(it, "gss", @corpus.sample_gss)
}

///|
test "golden/cypher" (it : @test.Test) {
  check(it, "cypher", @corpus.sample_cypher)
}

///|
test "golden/d" (it : @test.Test) {
  check(it, "d", @corpus.sample_d)
}

///|
test "golden/diff" (it : @test.Test) {
  check(it, "diff", @corpus.sample_diff)
}

///|
test "golden/django" (it : @test.Test) {
  check(it, "django", @corpus.sample_django)
}

///|
test "golden/dockerfile" (it : @test.Test) {
  check(it, "dockerfile", @corpus.sample_dockerfile)
}

///|
test "golden/dtd" (it : @test.Test) {
  check(it, "dtd", @corpus.sample_dtd)
}

///|
test "golden/dylan" (it : @test.Test) {
  check(it, "dylan", @corpus.sample_dylan)
}

///|
test "golden/ebnf" (it : @test.Test) {
  check(it, "ebnf", @corpus.sample_ebnf)
}

///|
test "golden/ecl" (it : @test.Test) {
  check(it, "ecl", @corpus.sample_ecl)
}

///|
test "golden/eiffel" (it : @test.Test) {
  check(it, "eiffel", @corpus.sample_eiffel)
}

///|
test "golden/elm" (it : @test.Test) {
  check(it, "elm", @corpus.sample_elm)
}

///|
test "golden/erlang" (it : @test.Test) {
  check(it, "erlang", @corpus.sample_erlang)
}

///|
test "golden/factor" (it : @test.Test) {
  check(it, "factor", @corpus.sample_factor)
}

///|
test "golden/fcl" (it : @test.Test) {
  check(it, "fcl", @corpus.sample_fcl)
}

///|
test "golden/forth" (it : @test.Test) {
  check(it, "forth", @corpus.sample_forth)
}

///|
test "golden/fortran" (it : @test.Test) {
  check(it, "fortran", @corpus.sample_fortran)
}

///|
test "golden/gas" (it : @test.Test) {
  check(it, "gas", @corpus.sample_gas)
}

///|
test "golden/gfm" (it : @test.Test) {
  check(it, "gfm", @corpus.sample_markdown)
}

///|
test "golden/gherkin" (it : @test.Test) {
  check(it, "gherkin", @corpus.sample_gherkin)
}

///|
test "golden/go" (it : @test.Test) {
  check(it, "go", @corpus.sample_go)
}

///|
test "golden/groovy" (it : @test.Test) {
  check(it, "groovy", @corpus.sample_groovy)
}

///|
test "golden/haml" (it : @test.Test) {
  check(it, "haml", @corpus.sample_haml)
}

///|
test "golden/handlebars" (it : @test.Test) {
  check(it, "handlebars", @corpus.sample_handlebars)
}

///|
test "golden/haskell-literate" (it : @test.Test) {
  check(it, "haskell-literate", @corpus.sample_haskell_literate)
}

///|
test "golden/haskell" (it : @test.Test) {
  check(it, "haskell", @corpus.sample_haskell)
}

///|
test "golden/haxe" (it : @test.Test) {
  check(it, "haxe", @corpus.sample_haxe)
}

///|
test "golden/hxml" (it : @test.Test) {
  check(it, "hxml", @corpus.sample_hxml)
}

///|
test "golden/htmlembedded" (it : @test.Test) {
  check(it, "htmlembedded", @corpus.sample_htmlembedded)
}

///|
test "golden/ejs" (it : @test.Test) {
  check(it, "ejs", @corpus.sample_ejs)
}

///|
test "golden/erb" (it : @test.Test) {
  check(it, "erb", @corpus.sample_erb)
}

///|
test "golden/jsp" (it : @test.Test) {
  check(it, "jsp", @corpus.sample_htmlembedded)
}

///|
test "golden/aspx" (it : @test.Test) {
  check(it, "aspx", @corpus.sample_htmlembedded)
}

///|
test "golden/htmlmixed" (it : @test.Test) {
  check(it, "htmlmixed", @corpus.sample_htmlmixed)
}

///|
test "golden/http" (it : @test.Test) {
  check(it, "http", @corpus.sample_http)
}

///|
test "golden/idl" (it : @test.Test) {
  check(it, "idl", @corpus.sample_idl)
}

///|
test "golden/javascript" (it : @test.Test) {
  check(it, "javascript", @corpus.sample_javascript)
}

///|
test "golden/typescript" (it : @test.Test) {
  check(it, "typescript", @corpus.sample_typescript)
}

///|
test "golden/json" (it : @test.Test) {
  check(it, "json", @corpus.sample_json)
}

///|
test "golden/jsonld" (it : @test.Test) {
  check(it, "jsonld", @corpus.sample_jsonld)
}

///|
test "golden/jinja2" (it : @test.Test) {
  check(it, "jinja2", @corpus.sample_jinja2)
}

///|
test "golden/jsx" (it : @test.Test) {
  check(it, "jsx", @corpus.sample_jsx)
}

///|
test "golden/tsx" (it : @test.Test) {
  check(it, "tsx", @corpus.sample_tsx)
}

///|
test "golden/julia" (it : @test.Test) {
  check(it, "julia", @corpus.sample_julia)
}

///|
test "golden/livescript" (it : @test.Test) {
  check(it, "livescript", @corpus.sample_livescript)
}

///|
test "golden/lua" (it : @test.Test) {
  check(it, "lua", @corpus.sample_lua)
}

///|
test "golden/markdown" (it : @test.Test) {
  check(it, "markdown", @corpus.sample_markdown)
}

///|
test "golden/mathematica" (it : @test.Test) {
  check(it, "mathematica", @corpus.sample_mathematica)
}

///|
test "golden/mbox" (it : @test.Test) {
  check(it, "mbox", @corpus.sample_mbox)
}

///|
test "golden/mirc" (it : @test.Test) {
  check(it, "mirc", @corpus.sample_mirc)
}

///|
test "golden/mllike" (it : @test.Test) {
  check(it, "mllike", @corpus.sample_mllike)
}

///|
test "golden/fsharp" (it : @test.Test) {
  check(it, "fsharp", @corpus.sample_fsharp)
}

///|
test "golden/sml" (it : @test.Test) {
  check(it, "sml", @corpus.sample_mllike)
}

///|
test "golden/ml" (it : @test.Test) {
  check(it, "ml", @corpus.sample_mllike)
}

///|
test "golden/modelica" (it : @test.Test) {
  check(it, "modelica", @corpus.sample_modelica)
}

///|
test "golden/moonbit" (it : @test.Test) {
  check(it, "moonbit", @corpus.sample_moonbit)
}

///|
test "golden/mscgen" (it : @test.Test) {
  check(it, "mscgen", @corpus.sample_mscgen)
}

///|
test "golden/xu" (it : @test.Test) {
  check(it, "xu", @corpus.sample_mscgen)
}

///|
test "golden/msgenny" (it : @test.Test) {
  check(it, "msgenny", @corpus.sample_mscgen)
}

///|
test "golden/mumps" (it : @test.Test) {
  check(it, "mumps", @corpus.sample_mumps)
}

///|
test "golden/nginx" (it : @test.Test) {
  check(it, "nginx", @corpus.sample_nginx)
}

///|
test "golden/nsis" (it : @test.Test) {
  check(it, "nsis", @corpus.sample_nsis)
}

///|
test "golden/ntriples" (it : @test.Test) {
  check(it, "ntriples", @corpus.sample_ntriples)
}

///|
test "golden/octave" (it : @test.Test) {
  check(it, "octave", @corpus.sample_octave)
}

///|
test "golden/oz" (it : @test.Test) {
  check(it, "oz", @corpus.sample_oz)
}

///|
test "golden/pascal" (it : @test.Test) {
  check(it, "pascal", @corpus.sample_pascal)
}

///|
test "golden/pegjs" (it : @test.Test) {
  check(it, "pegjs", @corpus.sample_pegjs)
}

///|
test "golden/perl" (it : @test.Test) {
  check(it, "perl", @corpus.sample_perl)
}

///|
test "golden/php" (it : @test.Test) {
  check(it, "php", @corpus.sample_php)
}

///|
test "golden/pig" (it : @test.Test) {
  check(it, "pig", @corpus.sample_pig)
}

///|
test "golden/powershell" (it : @test.Test) {
  check(it, "powershell", @corpus.sample_powershell)
}

///|
test "golden/properties" (it : @test.Test) {
  check(it, "properties", @corpus.sample_properties)
}

///|
test "golden/protobuf" (it : @test.Test) {
  check(it, "protobuf", @corpus.sample_protobuf)
}

///|
test "golden/pug" (it : @test.Test) {
  check(it, "pug", @corpus.sample_pug)
}

///|
test "golden/puppet" (it : @test.Test) {
  check(it, "puppet", @corpus.sample_puppet)
}

///|
test "golden/python" (it : @test.Test) {
  check(it, "python", @corpus.sample_python)
}

///|
test "golden/python2" (it : @test.Test) {
  check(it, "python2", @corpus.sample_python)
}

///|
test "golden/cython" (it : @test.Test) {
  check(it, "cython", @corpus.sample_python)
}

///|
test "golden/q" (it : @test.Test) {
  check(it, "q", @corpus.sample_q)
}

///|
test "golden/r" (it : @test.Test) {
  check(it, "r", @corpus.sample_r)
}

///|
test "golden/rpm" (it : @test.Test) {
  check(it, "rpm", @corpus.sample_rpm)
}

///|
test "golden/rpm-changes" (it : @test.Test) {
  check(it, "rpm-changes", @corpus.sample_rpm_changes)
}

///|
test "golden/rst" (it : @test.Test) {
  check(it, "rst", @corpus.sample_rst)
}

///|
test "golden/ruby" (it : @test.Test) {
  check(it, "ruby", @corpus.sample_ruby)
}

///|
test "golden/rust" (it : @test.Test) {
  check(it, "rust", @corpus.sample_rust)
}

///|
test "golden/sas" (it : @test.Test) {
  check(it, "sas", @corpus.sample_sas)
}

///|
test "golden/sass" (it : @test.Test) {
  check(it, "sass", @corpus.sample_sass)
}

///|
test "golden/scheme" (it : @test.Test) {
  check(it, "scheme", @corpus.sample_scheme)
}

///|
test "golden/shell" (it : @test.Test) {
  check(it, "shell", @corpus.sample_shell)
}

///|
test "golden/sieve" (it : @test.Test) {
  check(it, "sieve", @corpus.sample_sieve)
}

///|
test "golden/slim" (it : @test.Test) {
  check(it, "slim", @corpus.sample_slim)
}

///|
test "golden/smalltalk" (it : @test.Test) {
  check(it, "smalltalk", @corpus.sample_smalltalk)
}

///|
test "golden/smarty" (it : @test.Test) {
  check(it, "smarty", @corpus.sample_smarty)
}

///|
test "golden/solr" (it : @test.Test) {
  check(it, "solr", @corpus.sample_solr)
}

///|
test "golden/soy" (it : @test.Test) {
  check(it, "soy", @corpus.sample_soy)
}

///|
test "golden/sparql" (it : @test.Test) {
  check(it, "sparql", @corpus.sample_sparql)
}

///|
test "golden/spreadsheet" (it : @test.Test) {
  check(it, "spreadsheet", @corpus.sample_spreadsheet)
}

///|
test "golden/sql" (it : @test.Test) {
  check(it, "sql", @corpus.sample_sql)
}

///|
test "golden/mysql" (it : @test.Test) {
  check(it, "mysql", @corpus.sample_sql)
}

///|
test "golden/mariadb" (it : @test.Test) {
  check(it, "mariadb", @corpus.sample_sql)
}

///|
test "golden/sqlite" (it : @test.Test) {
  check(it, "sqlite", @corpus.sample_sql)
}

///|
test "golden/postgres" (it : @test.Test) {
  check(it, "postgres", @corpus.sample_sql)
}

///|
test "golden/mssql" (it : @test.Test) {
  check(it, "mssql", @corpus.sample_sql)
}

///|
test "golden/plsql" (it : @test.Test) {
  check(it, "plsql", @corpus.sample_sql)
}

///|
test "golden/hive" (it : @test.Test) {
  check(it, "hive", @corpus.sample_sql)
}

///|
test "golden/cassandra" (it : @test.Test) {
  check(it, "cassandra", @corpus.sample_sql)
}

///|
test "golden/gql" (it : @test.Test) {
  check(it, "gql", @corpus.sample_sql)
}

///|
test "golden/greenplum" (it : @test.Test) {
  check(it, "greenplum", @corpus.sample_sql)
}

///|
test "golden/sparksql" (it : @test.Test) {
  check(it, "sparksql", @corpus.sample_sql)
}

///|
test "golden/esper" (it : @test.Test) {
  check(it, "esper", @corpus.sample_sql)
}

///|
test "golden/trino" (it : @test.Test) {
  check(it, "trino", @corpus.sample_sql)
}

///|
test "golden/stex" (it : @test.Test) {
  check(it, "stex", @corpus.sample_stex)
}

///|
test "golden/stylus" (it : @test.Test) {
  check(it, "stylus", @corpus.sample_stylus)
}

///|
test "golden/swift" (it : @test.Test) {
  check(it, "swift", @corpus.sample_swift)
}

///|
test "golden/tcl" (it : @test.Test) {
  check(it, "tcl", @corpus.sample_tcl)
}

///|
test "golden/textile" (it : @test.Test) {
  check(it, "textile", @corpus.sample_textile)
}

///|
test "golden/tiddlywiki" (it : @test.Test) {
  check(it, "tiddlywiki", @corpus.sample_tiddlywiki)
}

///|
test "golden/tiki" (it : @test.Test) {
  check(it, "tiki", @corpus.sample_tiki)
}

///|
test "golden/toml" (it : @test.Test) {
  check(it, "toml", @corpus.sample_toml)
}

///|
test "golden/tornado" (it : @test.Test) {
  check(it, "tornado", @corpus.sample_tornado)
}

///|
test "golden/troff" (it : @test.Test) {
  check(it, "troff", @corpus.sample_troff)
}

///|
test "golden/ttcn-cfg" (it : @test.Test) {
  check(it, "ttcn-cfg", @corpus.sample_ttcn_cfg)
}

///|
test "golden/ttcn" (it : @test.Test) {
  check(it, "ttcn", @corpus.sample_ttcn)
}

///|
test "golden/turtle" (it : @test.Test) {
  check(it, "turtle", @corpus.sample_turtle)
}

///|
test "golden/twig" (it : @test.Test) {
  check(it, "twig", @corpus.sample_twig)
}

///|
test "golden/vb" (it : @test.Test) {
  check(it, "vb", @corpus.sample_vb)
}

///|
test "golden/vbscript" (it : @test.Test) {
  check(it, "vbscript", @corpus.sample_vbscript)
}

///|
test "golden/velocity" (it : @test.Test) {
  check(it, "velocity", @corpus.sample_velocity)
}

///|
test "golden/verilog" (it : @test.Test) {
  check(it, "verilog", @corpus.sample_verilog)
}

///|
test "golden/tlv" (it : @test.Test) {
  check(it, "tlv", @corpus.sample_tlv)
}

///|
test "golden/vhdl" (it : @test.Test) {
  check(it, "vhdl", @corpus.sample_vhdl)
}

///|
test "golden/vue" (it : @test.Test) {
  check(it, "vue", @corpus.sample_vue)
}

///|
test "golden/wast" (it : @test.Test) {
  check(it, "wast", @corpus.sample_wast)
}

///|
test "golden/webidl" (it : @test.Test) {
  check(it, "webidl", @corpus.sample_webidl)
}

///|
test "golden/xml" (it : @test.Test) {
  check(it, "xml", @corpus.sample_xml)
}

///|
test "golden/xquery" (it : @test.Test) {
  check(it, "xquery", @corpus.sample_xquery)
}

///|
test "golden/yacas" (it : @test.Test) {
  check(it, "yacas", @corpus.sample_yacas)
}

///|
test "golden/yaml-frontmatter" (it : @test.Test) {
  check(it, "yaml-frontmatter", @corpus.sample_yaml_frontmatter)
}

///|
test "golden/yaml" (it : @test.Test) {
  check(it, "yaml", @corpus.sample_yaml)
}

///|
test "golden/z80" (it : @test.Test) {
  check(it, "z80", @corpus.sample_z80)
}

///|
test "golden/ez80" (it : @test.Test) {
  check(it, "ez80", @corpus.sample_ez80)
}
