///|
fn show(source : String) -> String {
  @syntax.render(source, @cmake.mode().tokenizer().tokenize(source)[:])
}

///|
test "commands, references and conditions" {
  inspect(
    show(
      (
        #|# Top-level build
        #|cmake_minimum_required(VERSION 3.10)
        #|project (Foo LANGUAGES C CXX)
        #|set(VAR "a ${B} \$c" 'q')
        #|set(PATH_${ARCH} "${CMAKE_${LANG}_FLAGS}" lib${NAME}.so)
        #|option(WITH_TESTS "Build tests" ON)
        #|if(${X} STREQUAL "multi
        #|line" AND NOT DEFINED ENV{CI})
        #|  message(STATUS $ENV{HOME} 42 -1)
        #|elseif((A OR B) AND C)
        #|  target_link_libraries(foo PUBLIC $<$<CONFIG:Debug>:dbg> m)
        #|endif()
        #|function(add_thing name)
        #|  list(APPEND THINGS ${name})
        #|  return()
        #|endfunction()
        #|add_thing(x) # trailing
        #|IF(WIN32)
        #|ENDIF()
      ),
    ),
    content=(
      #|1|[comment # Top-level build]
      #|2|[function cmake_minimum_required][punctuation (]VERSION [number 3.10][punctuation )]
      #|3|[function project] [punctuation (]Foo LANGUAGES C CXX[punctuation )]
      #|4|[function set][punctuation (]VAR [string "a ][variable ${B}][string  ][escape \$][string c"] 'q'[punctuation )]
      #|5|[function set][punctuation (]PATH_[variable ${ARCH}] [string "][variable ${CMAKE_${LANG}_FLAGS}][string "] lib[variable ${NAME}].so[punctuation )]
      #|6|[function option][punctuation (]WITH_TESTS [string "Build tests"] [variable+builtin+readonly ON][punctuation )]
      #|7|[keyword if][punctuation (][variable ${X}] [keyword STREQUAL] [string "multi]
      #|8|[string line"] [keyword AND] [keyword NOT] [keyword DEFINED] ENV{CI}[punctuation )]
      #|9|  [function message][punctuation (]STATUS [variable $ENV{HOME}] [number 42] [number -1][punctuation )]
      #|10|[keyword elseif][punctuation ((]A [keyword OR] B[punctuation )] [keyword AND] C[punctuation )]
      #|11|  [function target_link_libraries][punctuation (]foo PUBLIC [meta $<$<CONFIG]:Debug[meta >]:dbg[meta >] m[punctuation )]
      #|12|[keyword endif][punctuation ()]
      #|13|[keyword function][punctuation (][function+declaration add_thing] name[punctuation )]
      #|14|  [function list][punctuation (]APPEND THINGS [variable ${name}][punctuation )]
      #|15|  [keyword return][punctuation ()]
      #|16|[keyword endfunction][punctuation ()]
      #|17|[function add_thing][punctuation (]x[punctuation )] [comment # trailing]
      #|18|[keyword IF][punctuation (]WIN32[punctuation )]
      #|19|[keyword ENDIF][punctuation ()]
      #|
    ),
  )
}

///|
test "bracket arguments and comments span lines" {
  inspect(
    show(
      (
        #|#[[ A bracket
        #|comment ]] message(after)
        #|#[==[ not closed by ]]
        #|still ]==]
        #|set(DOC [=[
        #|text with ]] and ${NOT_A_REF}
        #|]=] next)
        #|add_custom_command(
        #|  OUTPUT out.txt
        #|  COMMAND echo "a\tb\
        #|  c"
        #|)
      ),
    ),
    content=(
      #|1|[comment #[[ A bracket]
      #|2|[comment comment ]]] [function message][punctuation (]after[punctuation )]
      #|3|[comment #[==[ not closed by ]]]
      #|4|[comment still ]==]]
      #|5|[function set][punctuation (]DOC [string [=[]
      #|6|[string text with ]] and ${NOT_A_REF}]
      #|7|[string ]=]] next[punctuation )]
      #|8|[function add_custom_command][punctuation (]
      #|9|  OUTPUT out.txt
      #|10|  COMMAND echo [string "a][escape \t][string b][escape \]
      #|11|[string   c"]
      #|12|[punctuation )]
      #|
    ),
  )
}

///|
test "review: # inside an unquoted argument" {
  inspect(
    show(
      (
        #|message(foo#)
        #|  bar
        #|)
        #|set(X foo#[[a
        #|b]])
      ),
    ),
    content=(
      #|1|[function message][punctuation (]foo[comment #)]
      #|2|  bar
      #|3|[punctuation )]
      #|4|[function set][punctuation (]X foo[comment #[[a]
      #|5|[comment b]]][punctuation )]
      #|
    ),
  )
}

///|
test "review: generator expressions and declarations across lines" {
  inspect(
    show(
      (
        #|target_compile_options(foo PRIVATE
        #|  $<$<CXX_COMPILER_ID:GNU>:
        #|    -Wall
        #|  >
        #|)
        #|function(
        #|  my_func
        #|)
      ),
    ),
    content=(
      #|1|[function target_compile_options][punctuation (]foo PRIVATE
      #|2|  [meta $<$<CXX_COMPILER_ID]:GNU[meta >]:
      #|3|    -Wall
      #|4|  [meta >]
      #|5|[punctuation )]
      #|6|[keyword function][punctuation (]
      #|7|  [function+declaration my_func]
      #|8|[punctuation )]
      #|
    ),
  )
}
