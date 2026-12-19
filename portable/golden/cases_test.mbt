// One snapshot per language name accepted by `@highlight.tokenize`, covering every
// mode and dialect. Run `moon test -p bobzhang/codemirror-lang/golden --update`
// only for an intended change, and review the diff of __snapshot__/.

///|
test "golden/apl" (it : @test.Test) {
  check(it, "apl", sample_apl)
}

///|
test "golden/asciiarmor" (it : @test.Test) {
  check(it, "asciiarmor", sample_asciiarmor)
}

///|
test "golden/asn1" (it : @test.Test) {
  check(it, "asn1", sample_asn1)
}

///|
test "golden/asterisk" (it : @test.Test) {
  check(it, "asterisk", sample_asterisk)
}

///|
test "golden/brainfuck" (it : @test.Test) {
  check(it, "brainfuck", sample_brainfuck)
}

///|
test "golden/clike" (it : @test.Test) {
  check(it, "clike", sample_clike)
}

///|
test "golden/cpp" (it : @test.Test) {
  check(it, "cpp", sample_cpp)
}

///|
test "golden/csharp" (it : @test.Test) {
  check(it, "csharp", sample_csharp)
}

///|
test "golden/java" (it : @test.Test) {
  check(it, "java", sample_java)
}

///|
test "golden/kotlin" (it : @test.Test) {
  check(it, "kotlin", sample_kotlin)
}

///|
test "golden/scala" (it : @test.Test) {
  check(it, "scala", sample_scala)
}

///|
test "golden/dart" (it : @test.Test) {
  check(it, "dart", sample_dart)
}

///|
test "golden/glsl" (it : @test.Test) {
  check(it, "glsl", sample_clike)
}

///|
test "golden/nesc" (it : @test.Test) {
  check(it, "nesc", sample_clike)
}

///|
test "golden/objective-c" (it : @test.Test) {
  check(it, "objective-c", sample_objective_c)
}

///|
test "golden/objective-c++" (it : @test.Test) {
  check(it, "objective-c++", sample_objective_c + "\n" + sample_cpp)
}

///|
test "golden/squirrel" (it : @test.Test) {
  check(it, "squirrel", sample_clike)
}

///|
test "golden/ceylon" (it : @test.Test) {
  check(it, "ceylon", sample_java)
}

///|
test "golden/clojure" (it : @test.Test) {
  check(it, "clojure", sample_clojure)
}

///|
test "golden/cmake" (it : @test.Test) {
  check(it, "cmake", sample_cmake)
}

///|
test "golden/cobol" (it : @test.Test) {
  check(it, "cobol", sample_cobol)
}

///|
test "golden/coffeescript" (it : @test.Test) {
  check(it, "coffeescript", sample_coffeescript)
}

///|
test "golden/commonlisp" (it : @test.Test) {
  check(it, "commonlisp", sample_commonlisp)
}

///|
test "golden/crystal" (it : @test.Test) {
  check(it, "crystal", sample_crystal)
}

///|
test "golden/css" (it : @test.Test) {
  check(it, "css", sample_css)
}

///|
test "golden/scss" (it : @test.Test) {
  check(it, "scss", sample_scss)
}

///|
test "golden/less" (it : @test.Test) {
  check(it, "less", sample_less)
}

///|
test "golden/gss" (it : @test.Test) {
  check(it, "gss", sample_gss)
}

///|
test "golden/cypher" (it : @test.Test) {
  check(it, "cypher", sample_cypher)
}

///|
test "golden/d" (it : @test.Test) {
  check(it, "d", sample_d)
}

///|
test "golden/diff" (it : @test.Test) {
  check(it, "diff", sample_diff)
}

///|
test "golden/django" (it : @test.Test) {
  check(it, "django", sample_django)
}

///|
test "golden/dockerfile" (it : @test.Test) {
  check(it, "dockerfile", sample_dockerfile)
}

///|
test "golden/dtd" (it : @test.Test) {
  check(it, "dtd", sample_dtd)
}

///|
test "golden/dylan" (it : @test.Test) {
  check(it, "dylan", sample_dylan)
}

///|
test "golden/ebnf" (it : @test.Test) {
  check(it, "ebnf", sample_ebnf)
}

///|
test "golden/ecl" (it : @test.Test) {
  check(it, "ecl", sample_ecl)
}

///|
test "golden/eiffel" (it : @test.Test) {
  check(it, "eiffel", sample_eiffel)
}

///|
test "golden/elm" (it : @test.Test) {
  check(it, "elm", sample_elm)
}

///|
test "golden/erlang" (it : @test.Test) {
  check(it, "erlang", sample_erlang)
}

///|
test "golden/factor" (it : @test.Test) {
  check(it, "factor", sample_factor)
}

///|
test "golden/fcl" (it : @test.Test) {
  check(it, "fcl", sample_fcl)
}

///|
test "golden/forth" (it : @test.Test) {
  check(it, "forth", sample_forth)
}

///|
test "golden/fortran" (it : @test.Test) {
  check(it, "fortran", sample_fortran)
}

///|
test "golden/gas" (it : @test.Test) {
  check(it, "gas", sample_gas)
}

///|
test "golden/gfm" (it : @test.Test) {
  check(it, "gfm", sample_markdown)
}

///|
test "golden/gherkin" (it : @test.Test) {
  check(it, "gherkin", sample_gherkin)
}

///|
test "golden/go" (it : @test.Test) {
  check(it, "go", sample_go)
}

///|
test "golden/groovy" (it : @test.Test) {
  check(it, "groovy", sample_groovy)
}

///|
test "golden/haml" (it : @test.Test) {
  check(it, "haml", sample_haml)
}

///|
test "golden/handlebars" (it : @test.Test) {
  check(it, "handlebars", sample_handlebars)
}

///|
test "golden/haskell-literate" (it : @test.Test) {
  check(it, "haskell-literate", sample_haskell_literate)
}

///|
test "golden/haskell" (it : @test.Test) {
  check(it, "haskell", sample_haskell)
}

///|
test "golden/haxe" (it : @test.Test) {
  check(it, "haxe", sample_haxe)
}

///|
test "golden/hxml" (it : @test.Test) {
  check(it, "hxml", sample_hxml)
}

///|
test "golden/htmlembedded" (it : @test.Test) {
  check(it, "htmlembedded", sample_htmlembedded)
}

///|
test "golden/ejs" (it : @test.Test) {
  check(it, "ejs", sample_ejs)
}

///|
test "golden/erb" (it : @test.Test) {
  check(it, "erb", sample_erb)
}

///|
test "golden/jsp" (it : @test.Test) {
  check(it, "jsp", sample_htmlembedded)
}

///|
test "golden/aspx" (it : @test.Test) {
  check(it, "aspx", sample_htmlembedded)
}

///|
test "golden/htmlmixed" (it : @test.Test) {
  check(it, "htmlmixed", sample_htmlmixed)
}

///|
test "golden/http" (it : @test.Test) {
  check(it, "http", sample_http)
}

///|
test "golden/idl" (it : @test.Test) {
  check(it, "idl", sample_idl)
}

///|
test "golden/javascript" (it : @test.Test) {
  check(it, "javascript", sample_javascript)
}

///|
test "golden/typescript" (it : @test.Test) {
  check(it, "typescript", sample_typescript)
}

///|
test "golden/json" (it : @test.Test) {
  check(it, "json", sample_json)
}

///|
test "golden/jsonld" (it : @test.Test) {
  check(it, "jsonld", sample_jsonld)
}

///|
test "golden/jinja2" (it : @test.Test) {
  check(it, "jinja2", sample_jinja2)
}

///|
test "golden/jsx" (it : @test.Test) {
  check(it, "jsx", sample_jsx)
}

///|
test "golden/tsx" (it : @test.Test) {
  check(it, "tsx", sample_tsx)
}

///|
test "golden/julia" (it : @test.Test) {
  check(it, "julia", sample_julia)
}

///|
test "golden/livescript" (it : @test.Test) {
  check(it, "livescript", sample_livescript)
}

///|
test "golden/lua" (it : @test.Test) {
  check(it, "lua", sample_lua)
}

///|
test "golden/markdown" (it : @test.Test) {
  check(it, "markdown", sample_markdown)
}

///|
test "golden/mathematica" (it : @test.Test) {
  check(it, "mathematica", sample_mathematica)
}

///|
test "golden/mbox" (it : @test.Test) {
  check(it, "mbox", sample_mbox)
}

///|
test "golden/mirc" (it : @test.Test) {
  check(it, "mirc", sample_mirc)
}

///|
test "golden/mllike" (it : @test.Test) {
  check(it, "mllike", sample_mllike)
}

///|
test "golden/fsharp" (it : @test.Test) {
  check(it, "fsharp", sample_fsharp)
}

///|
test "golden/sml" (it : @test.Test) {
  check(it, "sml", sample_mllike)
}

///|
test "golden/ml" (it : @test.Test) {
  check(it, "ml", sample_mllike)
}

///|
test "golden/modelica" (it : @test.Test) {
  check(it, "modelica", sample_modelica)
}

///|
test "golden/moonbit" (it : @test.Test) {
  check(it, "moonbit", sample_moonbit)
}

///|
test "golden/mscgen" (it : @test.Test) {
  check(it, "mscgen", sample_mscgen)
}

///|
test "golden/xu" (it : @test.Test) {
  check(it, "xu", sample_mscgen)
}

///|
test "golden/msgenny" (it : @test.Test) {
  check(it, "msgenny", sample_mscgen)
}

///|
test "golden/mumps" (it : @test.Test) {
  check(it, "mumps", sample_mumps)
}

///|
test "golden/nginx" (it : @test.Test) {
  check(it, "nginx", sample_nginx)
}

///|
test "golden/nsis" (it : @test.Test) {
  check(it, "nsis", sample_nsis)
}

///|
test "golden/ntriples" (it : @test.Test) {
  check(it, "ntriples", sample_ntriples)
}

///|
test "golden/octave" (it : @test.Test) {
  check(it, "octave", sample_octave)
}

///|
test "golden/oz" (it : @test.Test) {
  check(it, "oz", sample_oz)
}

///|
test "golden/pascal" (it : @test.Test) {
  check(it, "pascal", sample_pascal)
}

///|
test "golden/pegjs" (it : @test.Test) {
  check(it, "pegjs", sample_pegjs)
}

///|
test "golden/perl" (it : @test.Test) {
  check(it, "perl", sample_perl)
}

///|
test "golden/php" (it : @test.Test) {
  check(it, "php", sample_php)
}

///|
test "golden/pig" (it : @test.Test) {
  check(it, "pig", sample_pig)
}

///|
test "golden/powershell" (it : @test.Test) {
  check(it, "powershell", sample_powershell)
}

///|
test "golden/properties" (it : @test.Test) {
  check(it, "properties", sample_properties)
}

///|
test "golden/protobuf" (it : @test.Test) {
  check(it, "protobuf", sample_protobuf)
}

///|
test "golden/pug" (it : @test.Test) {
  check(it, "pug", sample_pug)
}

///|
test "golden/puppet" (it : @test.Test) {
  check(it, "puppet", sample_puppet)
}

///|
test "golden/python" (it : @test.Test) {
  check(it, "python", sample_python)
}

///|
test "golden/python2" (it : @test.Test) {
  check(it, "python2", sample_python)
}

///|
test "golden/cython" (it : @test.Test) {
  check(it, "cython", sample_python)
}

///|
test "golden/q" (it : @test.Test) {
  check(it, "q", sample_q)
}

///|
test "golden/r" (it : @test.Test) {
  check(it, "r", sample_r)
}

///|
test "golden/rpm" (it : @test.Test) {
  check(it, "rpm", sample_rpm)
}

///|
test "golden/rpm-changes" (it : @test.Test) {
  check(it, "rpm-changes", sample_rpm_changes)
}

///|
test "golden/rst" (it : @test.Test) {
  check(it, "rst", sample_rst)
}

///|
test "golden/ruby" (it : @test.Test) {
  check(it, "ruby", sample_ruby)
}

///|
test "golden/rust" (it : @test.Test) {
  check(it, "rust", sample_rust)
}

///|
test "golden/sas" (it : @test.Test) {
  check(it, "sas", sample_sas)
}

///|
test "golden/sass" (it : @test.Test) {
  check(it, "sass", sample_sass)
}

///|
test "golden/scheme" (it : @test.Test) {
  check(it, "scheme", sample_scheme)
}

///|
test "golden/shell" (it : @test.Test) {
  check(it, "shell", sample_shell)
}

///|
test "golden/sieve" (it : @test.Test) {
  check(it, "sieve", sample_sieve)
}

///|
test "golden/slim" (it : @test.Test) {
  check(it, "slim", sample_slim)
}

///|
test "golden/smalltalk" (it : @test.Test) {
  check(it, "smalltalk", sample_smalltalk)
}

///|
test "golden/smarty" (it : @test.Test) {
  check(it, "smarty", sample_smarty)
}

///|
test "golden/solr" (it : @test.Test) {
  check(it, "solr", sample_solr)
}

///|
test "golden/soy" (it : @test.Test) {
  check(it, "soy", sample_soy)
}

///|
test "golden/sparql" (it : @test.Test) {
  check(it, "sparql", sample_sparql)
}

///|
test "golden/spreadsheet" (it : @test.Test) {
  check(it, "spreadsheet", sample_spreadsheet)
}

///|
test "golden/sql" (it : @test.Test) {
  check(it, "sql", sample_sql)
}

///|
test "golden/mysql" (it : @test.Test) {
  check(it, "mysql", sample_sql)
}

///|
test "golden/mariadb" (it : @test.Test) {
  check(it, "mariadb", sample_sql)
}

///|
test "golden/sqlite" (it : @test.Test) {
  check(it, "sqlite", sample_sql)
}

///|
test "golden/postgres" (it : @test.Test) {
  check(it, "postgres", sample_sql)
}

///|
test "golden/mssql" (it : @test.Test) {
  check(it, "mssql", sample_sql)
}

///|
test "golden/plsql" (it : @test.Test) {
  check(it, "plsql", sample_sql)
}

///|
test "golden/hive" (it : @test.Test) {
  check(it, "hive", sample_sql)
}

///|
test "golden/cassandra" (it : @test.Test) {
  check(it, "cassandra", sample_sql)
}

///|
test "golden/gql" (it : @test.Test) {
  check(it, "gql", sample_sql)
}

///|
test "golden/greenplum" (it : @test.Test) {
  check(it, "greenplum", sample_sql)
}

///|
test "golden/sparksql" (it : @test.Test) {
  check(it, "sparksql", sample_sql)
}

///|
test "golden/esper" (it : @test.Test) {
  check(it, "esper", sample_sql)
}

///|
test "golden/trino" (it : @test.Test) {
  check(it, "trino", sample_sql)
}

///|
test "golden/stex" (it : @test.Test) {
  check(it, "stex", sample_stex)
}

///|
test "golden/stylus" (it : @test.Test) {
  check(it, "stylus", sample_stylus)
}

///|
test "golden/swift" (it : @test.Test) {
  check(it, "swift", sample_swift)
}

///|
test "golden/tcl" (it : @test.Test) {
  check(it, "tcl", sample_tcl)
}

///|
test "golden/textile" (it : @test.Test) {
  check(it, "textile", sample_textile)
}

///|
test "golden/tiddlywiki" (it : @test.Test) {
  check(it, "tiddlywiki", sample_tiddlywiki)
}

///|
test "golden/tiki" (it : @test.Test) {
  check(it, "tiki", sample_tiki)
}

///|
test "golden/toml" (it : @test.Test) {
  check(it, "toml", sample_toml)
}

///|
test "golden/tornado" (it : @test.Test) {
  check(it, "tornado", sample_tornado)
}

///|
test "golden/troff" (it : @test.Test) {
  check(it, "troff", sample_troff)
}

///|
test "golden/ttcn-cfg" (it : @test.Test) {
  check(it, "ttcn-cfg", sample_ttcn_cfg)
}

///|
test "golden/ttcn" (it : @test.Test) {
  check(it, "ttcn", sample_ttcn)
}

///|
test "golden/turtle" (it : @test.Test) {
  check(it, "turtle", sample_turtle)
}

///|
test "golden/twig" (it : @test.Test) {
  check(it, "twig", sample_twig)
}

///|
test "golden/vb" (it : @test.Test) {
  check(it, "vb", sample_vb)
}

///|
test "golden/vbscript" (it : @test.Test) {
  check(it, "vbscript", sample_vbscript)
}

///|
test "golden/velocity" (it : @test.Test) {
  check(it, "velocity", sample_velocity)
}

///|
test "golden/verilog" (it : @test.Test) {
  check(it, "verilog", sample_verilog)
}

///|
test "golden/tlv" (it : @test.Test) {
  check(it, "tlv", sample_tlv)
}

///|
test "golden/vhdl" (it : @test.Test) {
  check(it, "vhdl", sample_vhdl)
}

///|
test "golden/vue" (it : @test.Test) {
  check(it, "vue", sample_vue)
}

///|
test "golden/wast" (it : @test.Test) {
  check(it, "wast", sample_wast)
}

///|
test "golden/webidl" (it : @test.Test) {
  check(it, "webidl", sample_webidl)
}

///|
test "golden/xml" (it : @test.Test) {
  check(it, "xml", sample_xml)
}

///|
test "golden/xquery" (it : @test.Test) {
  check(it, "xquery", sample_xquery)
}

///|
test "golden/yacas" (it : @test.Test) {
  check(it, "yacas", sample_yacas)
}

///|
test "golden/yaml-frontmatter" (it : @test.Test) {
  check(it, "yaml-frontmatter", sample_yaml_frontmatter)
}

///|
test "golden/yaml" (it : @test.Test) {
  check(it, "yaml", sample_yaml)
}

///|
test "golden/z80" (it : @test.Test) {
  check(it, "z80", sample_z80)
}

///|
test "golden/ez80" (it : @test.Test) {
  check(it, "ez80", sample_ez80)
}
