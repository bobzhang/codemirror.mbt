// Every adapter that builds on all targets registers its modes and MIME
// types, and tokenizes a sample line the same way on every backend. The
// snapshot is recorded on JavaScript, where the adapters match upstream
// CodeMirror 5 (the browser suite and mode fixtures check them there).

///|
let sample : String = "x = 1 # c -- d // e /* f */ \"s\" 'q' <t> {a} [b] (c) 2.5e3 :k @w $v; \u{1F600}"

///|
fn tokens(spec : String) -> String {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=2, tab_size=4),
    @mode.ModeSpec::new(spec),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new(sample, tab_size=4)
  let out = StringBuilder()
  while !stream.eol() {
    let style = state.token(stream)
    out.write_string("\{stream.start}-\{stream.pos}:\{style.unwrap_or("-")} ")
    stream.start = stream.pos
  }
  "\{mode.name} | " + out.to_string()
}

///|
test "apl registers and tokenizes the same on every target" {
  @apl.register()
  debug_inspect(
    tokens("apl"),
    content=(
      #|"apl | 0-1:keyword 1-2:- 2-3:function apl-equals 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/apl"),
    content=(
      #|"apl | 0-1:keyword 1-2:- 2-3:function apl-equals 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "asciiarmor registers and tokenizes the same on every target" {
  @asciiarmor.register()
  debug_inspect(
    tokens("asciiarmor"),
    content=(
      #|"asciiarmor | 0-70:error "
    ),
  )
}

///|
test "brainfuck registers and tokenizes the same on every target" {
  @brainfuck.register()
  debug_inspect(
    tokens("brainfuck"),
    content=(
      #|"brainfuck | 0-1:comment 1-2:- 2-3:comment 3-4:- 4-5:comment 5-6:- 6-7:comment 7-8:- 8-9:comment 9-10:- 10-11:comment 11-12:comment 12-13:- 13-14:comment 14-15:- 15-16:comment 16-17:comment 17-18:- 18-19:comment 19-20:- 20-21:comment 21-22:comment 22-23:- 23-24:comment 24-25:- 25-26:comment 26-27:comment 27-28:- 28-29:comment 29-30:comment 30-31:comment 31-32:- 32-33:comment 33-34:comment 34-35:comment 35-36:- 36-37:comment 37-38:comment 38-39:comment 39-40:- 40-41:comment 41-42:comment 42-43:comment 43-44:- 44-45:comment 45-46:comment 46-47:comment 47-48:- 48-49:comment 49-50:comment 50-51:comment 51-52:- 52-53:comment 53-54:comment 54-55:comment 55-56:comment 56-57:comment 57-58:- 58-59:comment 59-60:comment 60-61:- 61-62:comment 62-63:comment 63-64:- 64-65:comment 65-66:comment 66-67:comment 67-68:- 68-69:comment 69-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-brainfuck"),
    content=(
      #|"brainfuck | 0-1:comment 1-2:- 2-3:comment 3-4:- 4-5:comment 5-6:- 6-7:comment 7-8:- 8-9:comment 9-10:- 10-11:comment 11-12:comment 12-13:- 13-14:comment 14-15:- 15-16:comment 16-17:comment 17-18:- 18-19:comment 19-20:- 20-21:comment 21-22:comment 22-23:- 23-24:comment 24-25:- 25-26:comment 26-27:comment 27-28:- 28-29:comment 29-30:comment 30-31:comment 31-32:- 32-33:comment 33-34:comment 34-35:comment 35-36:- 36-37:comment 37-38:comment 38-39:comment 39-40:- 40-41:comment 41-42:comment 42-43:comment 43-44:- 44-45:comment 45-46:comment 46-47:comment 47-48:- 48-49:comment 49-50:comment 50-51:comment 51-52:- 52-53:comment 53-54:comment 54-55:comment 55-56:comment 56-57:comment 57-58:- 58-59:comment 59-60:comment 60-61:- 61-62:comment 62-63:comment 63-64:- 64-65:comment 65-66:comment 66-67:comment 67-68:- 68-69:comment 69-70:comment "
    ),
  )
}

///|
test "cmake registers and tokenizes the same on every target" {
  @cmake.register()
  debug_inspect(
    tokens("cmake"),
    content=(
      #|"cmake | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-cmake"),
    content=(
      #|"cmake | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "cobol registers and tokenizes the same on every target" {
  @cobol.register()
  debug_inspect(
    tokens("cobol"),
    content=(
      #|"cobol | 0-1:def 1-2:- 2-3:def 3-4:- 4-5:def 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-15:- 15-16:builtin 16-17:builtin 17-18:- 18-19:- 19-20:- 20-21:builtin 21-22:builtin 22-23:- 23-24:- 24-25:- 25-26:builtin 26-27:builtin 27-28:- 28-29:string 29-31:string 31-32:- 32-33:string 33-35:string 35-36:- 36-37:builtin 37-38:- 38-39:builtin 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-cobol"),
    content=(
      #|"cobol | 0-1:def 1-2:- 2-3:def 3-4:- 4-5:def 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-15:- 15-16:builtin 16-17:builtin 17-18:- 18-19:- 19-20:- 20-21:builtin 21-22:builtin 22-23:- 23-24:- 24-25:- 25-26:builtin 26-27:builtin 27-28:- 28-29:string 29-31:string 31-32:- 32-33:string 33-35:string 35-36:- 36-37:builtin 37-38:- 38-39:builtin 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "coffeescript registers and tokenizes the same on every target" {
  @coffeescript.register()
  debug_inspect(
    tokens("coffeescript"),
    content=(
      #|"coffeescript | 0-1:variable 1-2:- 2-3:punctuation 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "commonlisp registers and tokenizes the same on every target" {
  @commonlisp.register()
  debug_inspect(
    tokens("commonlisp"),
    content=(
      #|"commonlisp | 0-1:variable 1-2:- 2-3:variable 3-4:- 4-5:number 5-6:- 6-8:error 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:variable 22-23:- 23-24:variable 24-25:- 25-27:variable 27-28:- 28-31:string 31-32:- 32-33:- 33-34:variable 34-35:- 35-36:- 36-39:variable 39-40:- 40-43:variable 43-44:- 44-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-53:number 53-57:number 57-58:- 58-60:atom 60-61:- 61-62:- 62-63:variable 63-64:- 64-66:variable 66-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-common-lisp"),
    content=(
      #|"commonlisp | 0-1:variable 1-2:- 2-3:variable 3-4:- 4-5:number 5-6:- 6-8:error 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:variable 22-23:- 23-24:variable 24-25:- 25-27:variable 27-28:- 28-31:string 31-32:- 32-33:- 33-34:variable 34-35:- 35-36:- 36-39:variable 39-40:- 40-43:variable 43-44:- 44-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-53:number 53-57:number 57-58:- 58-60:atom 60-61:- 61-62:- 62-63:variable 63-64:- 64-66:variable 66-70:comment "
    ),
  )
}

///|
test "diff registers and tokenizes the same on every target" {
  @diff.register()
  debug_inspect(
    tokens("diff"),
    content=(
      #|"diff | 0-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-diff"),
    content=(
      #|"diff | 0-70:- "
    ),
  )
}

///|
test "dockerfile registers and tokenizes the same on every target" {
  @dockerfile.register()
  debug_inspect(
    tokens("dockerfile"),
    content=(
      #|"dockerfile | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-dockerfile"),
    content=(
      #|"dockerfile | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "dtd registers and tokenizes the same on every target" {
  @dtd.register()
  debug_inspect(
    tokens("dtd"),
    content=(
      #|"dtd | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:number 22-23:- 23-24:- 24-25:- 25-26:number 26-27:- 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-38:tag 38-39:- 39-40:- 40-42:tag 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:- 57-58:- 58-60:tag 60-61:- 61-63:tag 63-64:- 64-66:tag 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("application/xml-dtd"),
    content=(
      #|"dtd | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:number 22-23:- 23-24:- 24-25:- 25-26:number 26-27:- 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-38:tag 38-39:- 39-40:- 40-42:tag 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:- 57-58:- 58-60:tag 60-61:- 61-63:tag 63-64:- 64-66:tag 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "eiffel registers and tokenizes the same on every target" {
  @eiffel.register()
  debug_inspect(
    tokens("eiffel"),
    content=(
      #|"eiffel | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-eiffel"),
    content=(
      #|"eiffel | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
}

///|
test "elm registers and tokenizes the same on every target" {
  @elm.register()
  debug_inspect(
    tokens("elm"),
    content=(
      #|"elm | 0-1:def 1-2:- 2-3:keyword 3-4:- 4-5:number 5-6:- 6-7:error 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-elm"),
    content=(
      #|"elm | 0-1:def 1-2:- 2-3:keyword 3-4:- 4-5:number 5-6:- 6-7:error 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
}

///|
test "erlang registers and tokenizes the same on every target" {
  @erlang.register()
  debug_inspect(
    tokens("erlang"),
    content=(
      #|"erlang | 0-1:atom 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-9:bracket 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:atom 14-15:- 15-16:operator 16-17:operator 17-18:- 18-19:atom 19-20:- 20-21:operator 21-22:operator 22-23:- 23-24:atom 24-25:- 25-26:operator 26-27:operator 27-28:- 28-31:string 31-32:- 32-35:atom 35-36:- 36-37:operator 37-38:atom 38-39:operator 39-40:- 40-41:- 41-42:atom 42-43:- 43-44:- 44-45:- 45-46:atom 46-47:- 47-48:- 48-49:- 49-50:atom 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:atom 60-61:- 61-62:- 62-63:atom 63-64:- 64-66:number 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-erlang"),
    content=(
      #|"erlang | 0-1:atom 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-9:bracket 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:atom 14-15:- 15-16:operator 16-17:operator 17-18:- 18-19:atom 19-20:- 20-21:operator 21-22:operator 22-23:- 23-24:atom 24-25:- 25-26:operator 26-27:operator 27-28:- 28-31:string 31-32:- 32-35:atom 35-36:- 36-37:operator 37-38:atom 38-39:operator 39-40:- 40-41:- 41-42:atom 42-43:- 43-44:- 44-45:- 45-46:atom 46-47:- 47-48:- 48-49:- 49-50:atom 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:atom 60-61:- 61-62:- 62-63:atom 63-64:- 64-66:number 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "factor registers and tokenizes the same on every target" {
  @factor.register()
  debug_inspect(
    tokens("factor"),
    content=(
      #|"factor | 0-1:variable 1-2:- 2-3:keyword 3-4:- 4-5:number 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:builtin 22-23:- 23-24:keyword 24-25:- 25-27:variable 27-28:- 28-29:string 29-31:string 31-32:- 32-35:variable 35-36:- 36-39:builtin 39-40:- 40-43:variable 43-44:- 44-47:variable 47-48:- 48-51:builtin 51-52:- 52-57:variable 57-58:- 58-60:variable 60-61:- 61-63:variable 63-64:- 64-67:variable 67-68:- 68-70:variable "
    ),
  )
  debug_inspect(
    tokens("text/x-factor"),
    content=(
      #|"factor | 0-1:variable 1-2:- 2-3:keyword 3-4:- 4-5:number 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:builtin 22-23:- 23-24:keyword 24-25:- 25-27:variable 27-28:- 28-29:string 29-31:string 31-32:- 32-35:variable 35-36:- 36-39:builtin 39-40:- 40-43:variable 43-44:- 44-47:variable 47-48:- 48-51:builtin 51-52:- 52-57:variable 57-58:- 58-60:variable 60-61:- 61-63:variable 63-64:- 64-67:variable 67-68:- 68-70:variable "
    ),
  )
}

///|
test "forth registers and tokenizes the same on every target" {
  @forth.register()
  debug_inspect(
    tokens("forth"),
    content=(
      #|"forth | 0-2:atom 2-4:builtin 4-6:number 6-8:builtin 8-10:atom 10-13:atom 13-15:atom 15-18:atom 18-20:atom 20-23:atom 23-25:atom 25-28:builtin 28-32:atom 32-36:atom 36-40:atom 40-44:atom 44-48:atom 48-52:atom 52-58:number 58-61:atom 61-64:atom 64-68:atom 68-70:atom "
    ),
  )
  debug_inspect(
    tokens("text/x-forth"),
    content=(
      #|"forth | 0-2:atom 2-4:builtin 4-6:number 6-8:builtin 8-10:atom 10-13:atom 13-15:atom 15-18:atom 18-20:atom 20-23:atom 23-25:atom 25-28:builtin 28-32:atom 32-36:atom 36-40:atom 40-44:atom 44-48:atom 48-52:atom 52-58:number 58-61:atom 61-64:atom 64-68:atom 68-70:atom "
    ),
  )
}

///|
test "gherkin registers and tokenizes the same on every target" {
  @gherkin.register()
  debug_inspect(
    tokens("gherkin"),
    content=(
      #|"gherkin | 0-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-feature"),
    content=(
      #|"gherkin | 0-6:- 6-70:comment "
    ),
  )
}

///|
test "groovy registers and tokenizes the same on every target" {
  @groovy.register()
  debug_inspect(
    tokens("groovy"),
    content=(
      #|"groovy | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-12:operator 12-13:- 13-14:variable 14-15:- 15-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-groovy"),
    content=(
      #|"groovy | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-12:operator 12-13:- 13-14:variable 14-15:- 15-70:comment "
    ),
  )
}

///|
test "haskell-literate registers and tokenizes the same on every target" {
  @haskell_literate.register()
  debug_inspect(
    tokens("haskell-literate"),
    content=(
      #|"haskell-literate | 0-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-literate-haskell"),
    content=(
      #|"haskell-literate | 0-70:comment "
    ),
  )
}

///|
test "haxe registers and tokenizes the same on every target" {
  @haxe.register_modes()
  debug_inspect(
    tokens("haxe"),
    content=(
      #|"haxe | 0-1:variable 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:meta "
    ),
  )
  debug_inspect(
    tokens("hxml"),
    content=(
      #|"hxml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-haxe"),
    content=(
      #|"haxe | 0-1:variable 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:meta "
    ),
  )
  debug_inspect(
    tokens("text/x-hxml"),
    content=(
      #|"hxml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-70:comment "
    ),
  )
}

///|
test "http registers and tokenizes the same on every target" {
  @http.register()
  debug_inspect(
    tokens("http"),
    content=(
      #|"http | 0-70:error "
    ),
  )
  debug_inspect(
    tokens("message/http"),
    content=(
      #|"http | 0-70:error "
    ),
  )
}

///|
test "jinja2 registers and tokenizes the same on every target" {
  @jinja2.register()
  debug_inspect(
    tokens("jinja2"),
    content=(
      #|"jinja2 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:tag 7-8:variable 8-9:variable 9-10:variable 10-11:operator 11-12:operator 12-13:variable 13-14:variable 14-15:variable 15-16:variable 16-17:variable 17-18:variable 18-19:variable 19-20:variable 20-21:variable 21-22:operator 22-23:variable 23-24:variable 24-25:variable 25-26:operator 26-27:variable 27-28:variable 28-29:string 29-30:string 30-31:string 31-32:variable 32-33:string 33-34:string 34-35:string 35-36:variable 36-37:operator 37-38:variable 38-39:operator 39-40:variable 40-41:variable 41-42:variable 42-43:variable 43-44:variable 44-45:variable 45-46:variable 46-47:variable 47-48:variable 48-49:variable 49-50:variable 50-51:variable 51-55:number 55-56:variable 56-57:variable 57-58:variable 58-59:variable 59-60:variable 60-61:variable 61-62:variable 62-63:variable 63-64:variable 64-65:variable 65-66:variable 66-67:variable 67-68:variable 68-69:variable 69-70:variable "
    ),
  )
  debug_inspect(
    tokens("text/jinja2"),
    content=(
      #|"jinja2 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:tag 7-8:variable 8-9:variable 9-10:variable 10-11:operator 11-12:operator 12-13:variable 13-14:variable 14-15:variable 15-16:variable 16-17:variable 17-18:variable 18-19:variable 19-20:variable 20-21:variable 21-22:operator 22-23:variable 23-24:variable 24-25:variable 25-26:operator 26-27:variable 27-28:variable 28-29:string 29-30:string 30-31:string 31-32:variable 32-33:string 33-34:string 34-35:string 35-36:variable 36-37:operator 37-38:variable 38-39:operator 39-40:variable 40-41:variable 41-42:variable 42-43:variable 43-44:variable 44-45:variable 45-46:variable 46-47:variable 47-48:variable 48-49:variable 49-50:variable 50-51:variable 51-55:number 55-56:variable 56-57:variable 57-58:variable 58-59:variable 59-60:variable 60-61:variable 61-62:variable 62-63:variable 63-64:variable 64-65:variable 65-66:variable 66-67:variable 67-68:variable 68-69:variable 69-70:variable "
    ),
  )
}

///|
test "mscgen registers and tokenizes the same on every target" {
  @mscgen.register()
  debug_inspect(
    tokens("mscgen"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:operator 3-4:base 4-5:base 5-6:base 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mscgen"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:operator 3-4:base 4-5:base 5-6:base 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-xu"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:operator 3-4:base 4-5:base 5-6:base 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-msgenny"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:operator 3-4:base 4-5:base 5-6:base 6-70:comment "
    ),
  )
}

///|
test "mumps registers and tokenizes the same on every target" {
  @mumps.register()
  debug_inspect(
    tokens("mumps"),
    content=(
      #|"mumps | 0-1:tag 1-2:error 2-3:operator 3-4:error 4-5:number 5-6:error 6-7:operator 7-8:error 8-9:variable 9-10:error 10-11:operator 11-12:operator 12-13:error 13-14:variable 14-15:error 15-16:operator 16-17:operator 17-18:error 18-19:variable 19-20:error 20-21:operator 21-22:operator 22-23:error 23-24:variable 24-25:error 25-26:operator 26-27:operator 27-28:error 28-29:string 29-30:variable 30-31:string 31-32:error 32-33:operator 33-34:variable-2 34-35:operator 35-36:error 36-37:operator 37-38:variable 38-39:operator 39-40:error 40-41:error 41-42:variable 42-43:error 43-44:error 44-45:operator 45-46:variable 46-47:operator 47-48:error 48-49:bracket 49-50:variable-2 50-51:bracket 51-52:error 52-57:number 57-58:error 58-59:- 59-60:variable 60-61:error 61-62:string-2 62-63:variable 63-64:error 64-66:builtin 66-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mumps"),
    content=(
      #|"mumps | 0-1:tag 1-2:error 2-3:operator 3-4:error 4-5:number 5-6:error 6-7:operator 7-8:error 8-9:variable 9-10:error 10-11:operator 11-12:operator 12-13:error 13-14:variable 14-15:error 15-16:operator 16-17:operator 17-18:error 18-19:variable 19-20:error 20-21:operator 21-22:operator 22-23:error 23-24:variable 24-25:error 25-26:operator 26-27:operator 27-28:error 28-29:string 29-30:variable 30-31:string 31-32:error 32-33:operator 33-34:variable-2 34-35:operator 35-36:error 36-37:operator 37-38:variable 38-39:operator 39-40:error 40-41:error 41-42:variable 42-43:error 43-44:error 44-45:operator 45-46:variable 46-47:operator 47-48:error 48-49:bracket 49-50:variable-2 50-51:bracket 51-52:error 52-57:number 57-58:error 58-59:- 59-60:variable 60-61:error 61-62:string-2 62-63:variable 63-64:error 64-66:builtin 66-70:comment "
    ),
  )
}

///|
test "nginx registers and tokenizes the same on every target" {
  @nginx.register()
  debug_inspect(
    tokens("nginx"),
    content=(
      #|"nginx | 0-2:tag 2-3:- 3-4:- 4-6:tag 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-nginx-conf"),
    content=(
      #|"nginx | 0-2:tag 2-3:- 3-4:- 4-6:tag 6-70:comment "
    ),
  )
}

///|
test "ntriples registers and tokenizes the same on every target" {
  @ntriples.register()
  debug_inspect(
    tokens("ntriples"),
    content=(
      #|"ntriples | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:variable-2 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-39:variable 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-64:string-2 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "octave registers and tokenizes the same on every target" {
  @octave.register()
  debug_inspect(
    tokens("octave"),
    content=(
      #|"octave | 0-1:variable 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-octave"),
    content=(
      #|"octave | 0-1:variable 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "powershell registers and tokenizes the same on every target" {
  @powershell.register()
  debug_inspect(
    tokens("powershell"),
    content=(
      #|"powershell | 0-1:identifier 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("application/x-powershell"),
    content=(
      #|"powershell | 0-1:identifier 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "properties registers and tokenizes the same on every target" {
  @properties.register()
  debug_inspect(
    tokens("properties"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:- 3-4:quote 4-5:quote 5-6:quote 6-7:quote 7-8:quote 8-9:quote 9-10:quote 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:- 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:quote 66-67:quote 67-68:quote 68-69:quote 69-70:quote "
    ),
  )
  debug_inspect(
    tokens("text/x-properties"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:- 3-4:quote 4-5:quote 5-6:quote 6-7:quote 7-8:quote 8-9:quote 9-10:quote 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:- 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:quote 66-67:quote 67-68:quote 68-69:quote 69-70:quote "
    ),
  )
  debug_inspect(
    tokens("text/x-ini"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:- 3-4:quote 4-5:quote 5-6:quote 6-7:quote 7-8:quote 8-9:quote 9-10:quote 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:- 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:quote 66-67:quote 67-68:quote 68-69:quote 69-70:quote "
    ),
  )
}

///|
test "puppet registers and tokenizes the same on every target" {
  @puppet.register()
  debug_inspect(
    tokens("puppet"),
    content=(
      #|"puppet | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-puppet"),
    content=(
      #|"puppet | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "q registers and tokenizes the same on every target" {
  @q.register()
  debug_inspect(
    tokens("q"),
    content=(
      #|"q | 0-1:variable 1-2:whitespace 2-3:- 3-4:whitespace 4-5:number 5-6:whitespace 6-7:- 7-8:whitespace 8-9:variable 9-10:whitespace 10-11:- 11-12:- 12-13:whitespace 13-14:variable 14-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-q"),
    content=(
      #|"q | 0-1:variable 1-2:whitespace 2-3:- 3-4:whitespace 4-5:number 5-6:whitespace 6-7:- 7-8:whitespace 8-9:variable 9-10:whitespace 10-11:- 11-12:- 12-13:whitespace 13-14:variable 14-70:comment "
    ),
  )
}

///|
test "sas registers and tokenizes the same on every target" {
  @sas.register()
  debug_inspect(
    tokens("sas"),
    content=(
      #|"sas | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:- 14-15:- 15-16:operator 16-17:operator 17-18:- 18-19:- 19-20:- 20-22:comment 22-23:- 23-27:comment 27-28:- 28-29:string 29-31:string 31-32:- 32-33:string 33-35:string 35-36:- 36-37:operator 37-38:- 38-39:operator 39-40:- 40-41:operator 41-42:- 42-43:operator 43-44:- 44-45:operator 45-46:- 46-47:operator 47-48:- 48-49:operator 49-50:- 50-51:operator 51-52:- 52-57:number 57-58:- 58-59:operator 59-60:- 60-61:- 61-63:- 63-64:- 64-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-sas"),
    content=(
      #|"sas | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:- 14-15:- 15-16:operator 16-17:operator 17-18:- 18-19:- 19-20:- 20-22:comment 22-23:- 23-27:comment 27-28:- 28-29:string 29-31:string 31-32:- 32-33:string 33-35:string 35-36:- 36-37:operator 37-38:- 38-39:operator 39-40:- 40-41:operator 41-42:- 42-43:operator 43-44:- 44-45:operator 45-46:- 46-47:operator 47-48:- 48-49:operator 49-50:- 50-51:operator 51-52:- 52-57:number 57-58:- 58-59:operator 59-60:- 60-61:- 61-63:- 63-64:- 64-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "scheme registers and tokenizes the same on every target" {
  @scheme.register()
  debug_inspect(
    tokens("scheme"),
    content=(
      #|"scheme | 0-1:variable 1-2:- 2-3:variable 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:variable 22-23:- 23-24:variable 24-25:- 25-27:variable 27-28:- 28-29:string 29-31:string 31-32:- 32-34:atom 34-35:atom 35-36:- 36-39:variable 39-40:- 40-42:variable 42-43:variable 43-44:- 44-45:bracket 45-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-57:number 57-58:- 58-60:variable 60-61:- 61-63:variable 63-64:- 64-66:variable 66-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-scheme"),
    content=(
      #|"scheme | 0-1:variable 1-2:- 2-3:variable 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable 9-10:- 10-12:variable 12-13:- 13-14:variable 14-15:- 15-17:variable 17-18:- 18-19:variable 19-20:- 20-22:variable 22-23:- 23-24:variable 24-25:- 25-27:variable 27-28:- 28-29:string 29-31:string 31-32:- 32-34:atom 34-35:atom 35-36:- 36-39:variable 39-40:- 40-42:variable 42-43:variable 43-44:- 44-45:bracket 45-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-57:number 57-58:- 58-60:variable 60-61:- 61-63:variable 63-64:- 64-66:variable 66-70:comment "
    ),
  )
}

///|
test "sieve registers and tokenizes the same on every target" {
  @sieve.register()
  debug_inspect(
    tokens("sieve"),
    content=(
      #|"sieve | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("application/sieve"),
    content=(
      #|"sieve | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "smalltalk registers and tokenizes the same on every target" {
  @smalltalk.register()
  debug_inspect(
    tokens("smalltalk"),
    content=(
      #|"smalltalk | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:meta 7-8:- 8-9:- 9-10:- 10-12:operator 12-13:- 13-14:variable 14-15:- 15-17:operator 17-18:- 18-19:variable 19-20:- 20-22:operator 22-23:- 23-24:variable 24-25:- 25-27:operator 27-28:- 28-31:comment 31-32:- 32-35:string 35-36:- 36-37:operator 37-38:variable 38-39:operator 39-40:- 40-41:bracket 41-42:variable 42-43:bracket 43-44:- 44-45:bracket 45-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-53:number 53-54:operator 54-57:number 57-58:- 58-59:operator 59-60:variable 60-61:- 61-62:operator 62-63:variable 63-64:- 64-66:string-2 66-67:operator 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-stsrc"),
    content=(
      #|"smalltalk | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:meta 7-8:- 8-9:- 9-10:- 10-12:operator 12-13:- 13-14:variable 14-15:- 15-17:operator 17-18:- 18-19:variable 19-20:- 20-22:operator 22-23:- 23-24:variable 24-25:- 25-27:operator 27-28:- 28-31:comment 31-32:- 32-35:string 35-36:- 36-37:operator 37-38:variable 38-39:operator 39-40:- 40-41:bracket 41-42:variable 42-43:bracket 43-44:- 44-45:bracket 45-46:variable 46-47:bracket 47-48:- 48-49:bracket 49-50:variable 50-51:bracket 51-52:- 52-53:number 53-54:operator 54-57:number 57-58:- 58-59:operator 59-60:variable 60-61:- 61-62:operator 62-63:variable 63-64:- 64-66:string-2 66-67:operator 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "solr registers and tokenizes the same on every target" {
  @solr.register()
  debug_inspect(
    tokens("solr"),
    content=(
      #|"solr | 0-1:string 1-2:- 2-3:string 3-4:- 4-5:number 5-6:- 6-7:string 7-8:- 8-9:string 9-10:- 10-11:operator negative 11-12:operator negative 12-13:- 13-14:string 14-15:- 15-17:string 17-18:- 18-19:string 19-20:- 20-21:string 21-22:operator 22-23:- 23-24:string 24-25:- 25-26:operator 26-27:string 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-39:string 39-40:- 40-41:- 41-42:string 42-43:- 43-44:- 44-45:- 45-46:string 46-47:- 47-48:- 48-49:- 49-50:string 50-51:- 51-52:- 52-57:string 57-58:- 58-59:- 59-60:string 60-61:- 61-63:string 63-64:- 64-67:string 67-68:- 68-70:string "
    ),
  )
  debug_inspect(
    tokens("text/x-solr"),
    content=(
      #|"solr | 0-1:string 1-2:- 2-3:string 3-4:- 4-5:number 5-6:- 6-7:string 7-8:- 8-9:string 9-10:- 10-11:operator negative 11-12:operator negative 12-13:- 13-14:string 14-15:- 15-17:string 17-18:- 18-19:string 19-20:- 20-21:string 21-22:operator 22-23:- 23-24:string 24-25:- 25-26:operator 26-27:string 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-39:string 39-40:- 40-41:- 41-42:string 42-43:- 43-44:- 44-45:- 45-46:string 46-47:- 47-48:- 48-49:- 49-50:string 50-51:- 51-52:- 52-57:string 57-58:- 58-59:- 59-60:string 60-61:- 61-63:string 63-64:- 64-67:string 67-68:- 68-70:string "
    ),
  )
}

///|
test "spreadsheet registers and tokenizes the same on every target" {
  @spreadsheet.register()
  debug_inspect(
    tokens("spreadsheet"),
    content=(
      #|"spreadsheet | 0-1:variable-2 1-2:- 2-3:atom 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable-2 9-10:- 10-11:atom 11-12:atom 12-13:- 13-14:variable-2 14-15:- 15-16:atom 16-17:atom 17-18:- 18-19:variable-2 19-20:- 20-21:atom 21-22:atom 22-23:- 23-24:variable-2 24-25:- 25-26:atom 26-27:atom 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-37:atom 37-38:variable-2 38-39:- 39-40:- 40-41:bracket 41-42:variable-2 42-43:bracket 43-44:- 44-45:bracket 45-46:operator 46-47:bracket 47-48:- 48-49:bracket 49-50:variable-2 50-51:bracket 51-52:- 52-53:number 53-54:atom 54-57:error 57-58:- 58-59:operator 59-60:variable-2 60-61:- 61-62:- 62-63:variable-2 63-64:- 64-65:builtin 65-66:variable-2 66-67:atom 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-spreadsheet"),
    content=(
      #|"spreadsheet | 0-1:variable-2 1-2:- 2-3:atom 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:variable-2 9-10:- 10-11:atom 11-12:atom 12-13:- 13-14:variable-2 14-15:- 15-16:atom 16-17:atom 17-18:- 18-19:variable-2 19-20:- 20-21:atom 21-22:atom 22-23:- 23-24:variable-2 24-25:- 25-26:atom 26-27:atom 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-37:atom 37-38:variable-2 38-39:- 39-40:- 40-41:bracket 41-42:variable-2 42-43:bracket 43-44:- 44-45:bracket 45-46:operator 46-47:bracket 47-48:- 48-49:bracket 49-50:variable-2 50-51:bracket 51-52:- 52-53:number 53-54:atom 54-57:error 57-58:- 58-59:operator 59-60:variable-2 60-61:- 61-62:- 62-63:variable-2 63-64:- 64-65:builtin 65-66:variable-2 66-67:atom 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "stex registers and tokenizes the same on every target" {
  @stex.register()
  debug_inspect(
    tokens("stex"),
    content=(
      #|"stex | 0-1:- 1-2:- 2-3:- 3-5:- 5-6:- 6-7:- 7-9:- 9-12:- 12-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-38:- 38-39:- 39-40:- 40-41:bracket 41-42:- 42-43:bracket 43-44:- 44-45:bracket 45-46:- 46-47:bracket 47-48:- 48-50:- 50-51:- 51-53:- 53-57:- 57-58:- 58-60:- 60-61:- 61-63:- 63-64:- 64-65:keyword 65-66:variable-2 66-67:- 67-68:- 68-69:error 69-70:error "
    ),
  )
  debug_inspect(
    tokens("text/x-stex"),
    content=(
      #|"stex | 0-1:- 1-2:- 2-3:- 3-5:- 5-6:- 6-7:- 7-9:- 9-12:- 12-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-38:- 38-39:- 39-40:- 40-41:bracket 41-42:- 42-43:bracket 43-44:- 44-45:bracket 45-46:- 46-47:bracket 47-48:- 48-50:- 50-51:- 51-53:- 53-57:- 57-58:- 58-60:- 60-61:- 61-63:- 63-64:- 64-65:keyword 65-66:variable-2 66-67:- 67-68:- 68-69:error 69-70:error "
    ),
  )
  debug_inspect(
    tokens("text/x-latex"),
    content=(
      #|"stex | 0-1:- 1-2:- 2-3:- 3-5:- 5-6:- 6-7:- 7-9:- 9-12:- 12-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-38:- 38-39:- 39-40:- 40-41:bracket 41-42:- 42-43:bracket 43-44:- 44-45:bracket 45-46:- 46-47:bracket 47-48:- 48-50:- 50-51:- 51-53:- 53-57:- 57-58:- 58-60:- 60-61:- 61-63:- 63-64:- 64-65:keyword 65-66:variable-2 66-67:- 67-68:- 68-69:error 69-70:error "
    ),
  )
}

///|
test "tcl registers and tokenizes the same on every target" {
  @tcl.register()
  debug_inspect(
    tokens("tcl"),
    content=(
      #|"tcl | 0-1:- 1-2:- 2-3:comment 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-tcl"),
    content=(
      #|"tcl | 0-1:- 1-2:- 2-3:comment 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "textile registers and tokenizes the same on every target" {
  @textile.register()
  debug_inspect(
    tokens("textile"),
    content=(
      #|"textile | 0-2:- 2-3:- 3-10:- 10-12:- 12-21:- 21-22:- 22-25:- 25-26:- 26-28:- 28-29:- 29-30:- 30-31:- 31-36:- 36-37:- 37-44:- 44-45:- 45-48:- 48-51:tag 51-61:- 61-62:- 62-70:- "
    ),
  )
  debug_inspect(
    tokens("text/x-textile"),
    content=(
      #|"textile | 0-2:- 2-3:- 3-10:- 10-12:- 12-21:- 21-22:- 22-25:- 25-26:- 26-28:- 28-29:- 29-30:- 30-31:- 31-36:- 36-37:- 37-44:- 44-45:- 45-48:- 48-51:tag 51-61:- 61-62:- 62-70:- "
    ),
  )
}

///|
test "tiddlywiki registers and tokenizes the same on every target" {
  @tiddlywiki.register()
  debug_inspect(
    tokens("tiddlywiki"),
    content=(
      #|"tiddlywiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:brace 12-13:- 13-14:- 14-15:- 15-70:em "
    ),
  )
  debug_inspect(
    tokens("text/x-tiddlywiki"),
    content=(
      #|"tiddlywiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:brace 12-13:- 13-14:- 14-15:- 15-70:em "
    ),
  )
}

///|
test "tiki registers and tokenizes the same on every target" {
  @tiki.register()
  debug_inspect(
    tokens("tiki"),
    content=(
      #|"tiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-70:error tw-deleted "
    ),
  )
  debug_inspect(
    tokens("text/tiki"),
    content=(
      #|"tiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-70:error tw-deleted "
    ),
  )
}

///|
test "toml registers and tokenizes the same on every target" {
  @toml.register()
  debug_inspect(
    tokens("toml"),
    content=(
      #|"toml | 0-1:property 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-toml"),
    content=(
      #|"toml | 0-1:property 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-70:comment "
    ),
  )
}

///|
test "troff registers and tokenizes the same on every target" {
  @troff.register()
  debug_inspect(
    tokens("troff"),
    content=(
      #|"troff | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-38:- 38-39:- 39-40:- 40-42:- 42-43:- 43-44:- 44-46:- 46-47:- 47-48:- 48-50:- 50-51:- 51-52:- 52-53:- 53-57:- 57-58:- 58-60:- 60-61:- 61-63:- 63-64:- 64-66:- 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "velocity registers and tokenizes the same on every target" {
  @velocity.register()
  debug_inspect(
    tokens("velocity"),
    content=(
      #|"velocity | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:operator 12-13:- 13-14:- 14-15:- 15-17:operator 17-18:- 18-19:- 19-20:- 20-22:operator 22-23:- 23-24:- 24-25:- 25-27:operator 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-37:operator 37-38:- 38-39:operator 39-40:- 40-41:- 41-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:operator 59-60:- 60-61:- 61-63:- 63-64:- 64-66:builtin 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/velocity"),
    content=(
      #|"velocity | 0-1:- 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-12:operator 12-13:- 13-14:- 14-15:- 15-17:operator 17-18:- 18-19:- 19-20:- 20-22:operator 22-23:- 23-24:- 24-25:- 25-27:operator 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-34:- 34-35:- 35-36:- 36-37:operator 37-38:- 38-39:operator 39-40:- 40-41:- 41-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:operator 59-60:- 60-61:- 61-63:- 63-64:- 64-66:builtin 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "vhdl registers and tokenizes the same on every target" {
  @vhdl.register()
  debug_inspect(
    tokens("vhdl"),
    content=(
      #|"vhdl | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:operator 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-vhdl"),
    content=(
      #|"vhdl | 0-1:variable 1-2:- 2-3:operator 3-4:- 4-5:number 5-6:- 6-7:operator 7-8:- 8-9:variable 9-10:- 10-70:comment "
    ),
  )
}

///|
test "wast registers and tokenizes the same on every target" {
  @wast.register()
  debug_inspect(
    tokens("wast"),
    content=(
      #|"wast | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-66:variable-2 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
  debug_inspect(
    tokens("text/webassembly"),
    content=(
      #|"wast | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:number 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:number 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-66:variable-2 66-67:- 67-68:- 68-69:- 69-70:- "
    ),
  )
}

///|
test "xquery registers and tokenizes the same on every target" {
  @xquery.register()
  debug_inspect(
    tokens("xquery"),
    content=(
      #|"xquery | 0-1:variable 1-2:- 2-3:keyword 3-4:- 4-5:atom 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-11:keyword 11-12:keyword 12-13:- 13-14:variable 14-15:- 15-16:keyword 16-17:keyword 17-18:- 18-19:variable 19-20:- 20-21:keyword 21-22:keyword 22-23:- 23-24:variable 24-25:- 25-26:keyword 26-27:keyword 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-39:tag 39-40:- 40-41:- 41-42:variable 42-43:- 43-44:- 44-45:variable 45-46:variable 46-47:variable 47-48:- 48-49:variable 49-50:variable 50-51:variable 51-52:- 52-53:variable 53-54:variable 54-55:variable 55-56:variable 56-57:variable 57-58:- 58-59:variable 59-60:variable 60-61:- 61-62:variable 62-63:variable 63-64:- 64-65:variable 65-66:variable 66-67:variable 67-68:- 68-69:variable 69-70:variable "
    ),
  )
  debug_inspect(
    tokens("application/xquery"),
    content=(
      #|"xquery | 0-1:variable 1-2:- 2-3:keyword 3-4:- 4-5:atom 5-6:- 6-7:variable 7-8:- 8-9:variable 9-10:- 10-11:keyword 11-12:keyword 12-13:- 13-14:variable 14-15:- 15-16:keyword 16-17:keyword 17-18:- 18-19:variable 19-20:- 20-21:keyword 21-22:keyword 22-23:- 23-24:variable 24-25:- 25-26:keyword 26-27:keyword 27-28:- 28-31:string 31-32:- 32-35:string 35-36:- 36-39:tag 39-40:- 40-41:- 41-42:variable 42-43:- 43-44:- 44-45:variable 45-46:variable 46-47:variable 47-48:- 48-49:variable 49-50:variable 50-51:variable 51-52:- 52-53:variable 53-54:variable 54-55:variable 55-56:variable 56-57:variable 57-58:- 58-59:variable 59-60:variable 60-61:- 61-62:variable 62-63:variable 63-64:- 64-65:variable 65-66:variable 66-67:variable 67-68:- 68-69:variable 69-70:variable "
    ),
  )
}

///|
test "yacas registers and tokenizes the same on every target" {
  @yacas.register()
  debug_inspect(
    tokens("yacas"),
    content=(
      #|"yacas | 0-1:variable-2 1-2:- 2-3:operator 3-4:- 4-7:qualifier 7-8:- 8-9:variable-2 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:variable-2 14-15:- 15-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-yacas"),
    content=(
      #|"yacas | 0-1:variable-2 1-2:- 2-3:operator 3-4:- 4-7:qualifier 7-8:- 8-9:variable-2 9-10:- 10-11:operator 11-12:operator 12-13:- 13-14:variable-2 14-15:- 15-70:comment "
    ),
  )
}

///|
test "yaml registers and tokenizes the same on every target" {
  @yaml.register()
  debug_inspect(
    tokens("yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-70:comment "
    ),
  )
}

///|
test "z80 registers and tokenizes the same on every target" {
  @z80.register()
  debug_inspect(
    tokens("z80"),
    content=(
      #|"z80 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-35:number 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-57:def 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-z80"),
    content=(
      #|"z80 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-35:number 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-57:def 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-70:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-ez80"),
    content=(
      #|"z80 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-31:string 31-32:- 32-35:number 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-70:comment "
    ),
  )
}
