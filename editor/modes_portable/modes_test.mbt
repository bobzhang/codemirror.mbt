// Every adapter that builds on all targets registers its modes and MIME
// types when it is linked (its `fn init`; the tests never call `register`), and tokenizes a sample line the same way on every backend. The
// snapshot is recorded on JavaScript, where the adapters match upstream
// CodeMirror 5 (the browser suite and mode fixtures check them there).

///|
let sample : String = "xu msc x = 1 # c -- d // e /* f */ \"s\" 'q' <t> {a} [b] (c) 2.5e3 :k @w $v; \u{1F600}"

///|
/// The mode a spec resolves to, and the tokens of `sample` in it. Fails if
/// the tokenizer stops advancing.
fn tokens(spec : String) -> String raise {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=2, tab_size=4),
    @mode.ModeSpec::new(spec),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new(sample, tab_size=4)
  let out = StringBuilder()
  while !stream.eol() {
    let mut style = None
    // As the highlighter does: a token must advance within ten tries.
    for tries = 0; stream.pos == stream.start; tries = tries + 1 {
      if tries == 10 {
        fail("\{spec} does not advance at offset \{stream.pos}")
      }
      style = state.token(stream)
    }
    out.write_string("\{stream.start}-\{stream.pos}:\{style.unwrap_or("-")} ")
    stream.start = stream.pos
  }
  "\{mode.name} | " + out.to_string()
}

///|
test "apl registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("apl"),
    content=(
      #|"apl | 0-2:keyword 2-3:- 3-6:keyword 6-7:- 7-8:keyword 8-9:- 9-10:function apl-equals 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/apl"),
    content=(
      #|"apl | 0-2:keyword 2-3:- 3-6:keyword 6-7:- 7-8:keyword 8-9:- 9-10:function apl-equals 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "asciiarmor registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("asciiarmor"),
    content=(
      #|"asciiarmor | 0-77:error "
    ),
  )
}

///|
test "brainfuck registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("brainfuck"),
    content=(
      #|"brainfuck | 0-1:comment 1-2:comment 2-3:- 3-4:comment 4-5:comment 5-6:comment 6-7:- 7-8:comment 8-9:- 9-10:comment 10-11:- 11-12:comment 12-13:- 13-14:comment 14-15:- 15-16:comment 16-17:- 17-18:comment 18-19:comment 19-20:- 20-21:comment 21-22:- 22-23:comment 23-24:comment 24-25:- 25-26:comment 26-27:- 27-28:comment 28-29:comment 29-30:- 30-31:comment 31-32:- 32-33:comment 33-34:comment 34-35:- 35-36:comment 36-37:comment 37-38:comment 38-39:- 39-40:comment 40-41:comment 41-42:comment 42-43:- 43-44:comment 44-45:comment 45-46:comment 46-47:- 47-48:comment 48-49:comment 49-50:comment 50-51:- 51-52:comment 52-53:comment 53-54:comment 54-55:- 55-56:comment 56-57:comment 57-58:comment 58-59:- 59-60:comment 60-61:comment 61-62:comment 62-63:comment 63-64:comment 64-65:- 65-66:comment 66-67:comment 67-68:- 68-69:comment 69-70:comment 70-71:- 71-72:comment 72-73:comment 73-74:comment 74-75:- 75-76:comment 76-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-brainfuck"),
    content=(
      #|"brainfuck | 0-1:comment 1-2:comment 2-3:- 3-4:comment 4-5:comment 5-6:comment 6-7:- 7-8:comment 8-9:- 9-10:comment 10-11:- 11-12:comment 12-13:- 13-14:comment 14-15:- 15-16:comment 16-17:- 17-18:comment 18-19:comment 19-20:- 20-21:comment 21-22:- 22-23:comment 23-24:comment 24-25:- 25-26:comment 26-27:- 27-28:comment 28-29:comment 29-30:- 30-31:comment 31-32:- 32-33:comment 33-34:comment 34-35:- 35-36:comment 36-37:comment 37-38:comment 38-39:- 39-40:comment 40-41:comment 41-42:comment 42-43:- 43-44:comment 44-45:comment 45-46:comment 46-47:- 47-48:comment 48-49:comment 49-50:comment 50-51:- 51-52:comment 52-53:comment 53-54:comment 54-55:- 55-56:comment 56-57:comment 57-58:comment 58-59:- 59-60:comment 60-61:comment 61-62:comment 62-63:comment 63-64:comment 64-65:- 65-66:comment 66-67:comment 67-68:- 68-69:comment 69-70:comment 70-71:- 71-72:comment 72-73:comment 73-74:comment 74-75:- 75-76:comment 76-77:comment "
    ),
  )
}

///|
test "cmake registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("cmake"),
    content=(
      #|"cmake | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-cmake"),
    content=(
      #|"cmake | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "cobol registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("cobol"),
    content=(
      #|"cobol | 0-1:def 1-2:def 2-3:- 3-4:def 4-5:def 5-6:def 6-7:- 7-8:- 8-9:- 9-10:builtin 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-23:builtin 23-24:builtin 24-25:- 25-26:- 26-27:- 27-28:builtin 28-29:builtin 29-30:- 30-31:- 31-32:- 32-33:builtin 33-34:builtin 34-35:- 35-36:string 36-38:string 38-39:- 39-40:string 40-42:string 42-43:- 43-44:builtin 44-45:- 45-46:builtin 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-77:header "
    ),
  )
  debug_inspect(
    tokens("text/x-cobol"),
    content=(
      #|"cobol | 0-1:def 1-2:def 2-3:- 3-4:def 4-5:def 5-6:def 6-7:- 7-8:- 8-9:- 9-10:builtin 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-23:builtin 23-24:builtin 24-25:- 25-26:- 26-27:- 27-28:builtin 28-29:builtin 29-30:- 30-31:- 31-32:- 32-33:builtin 33-34:builtin 34-35:- 35-36:string 36-38:string 38-39:- 39-40:string 40-42:string 42-43:- 43-44:builtin 44-45:- 45-46:builtin 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-77:header "
    ),
  )
}

///|
test "coffeescript registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("coffeescript"),
    content=(
      #|"coffeescript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:punctuation 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "commonlisp registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("commonlisp"),
    content=(
      #|"commonlisp | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:variable 10-11:- 11-12:number 12-13:- 13-15:error 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:variable 29-30:- 30-31:variable 31-32:- 32-34:variable 34-35:- 35-38:string 38-39:- 39-40:- 40-41:variable 41-42:- 42-43:- 43-46:variable 46-47:- 47-50:variable 50-51:- 51-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-60:number 60-64:number 64-65:- 65-67:atom 67-68:- 68-69:- 69-70:variable 70-71:- 71-73:variable 73-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-common-lisp"),
    content=(
      #|"commonlisp | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:variable 10-11:- 11-12:number 12-13:- 13-15:error 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:variable 29-30:- 30-31:variable 31-32:- 32-34:variable 34-35:- 35-38:string 38-39:- 39-40:- 40-41:variable 41-42:- 42-43:- 43-46:variable 46-47:- 47-50:variable 50-51:- 51-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-60:number 60-64:number 64-65:- 65-67:atom 67-68:- 68-69:- 69-70:variable 70-71:- 71-73:variable 73-77:comment "
    ),
  )
}

///|
test "diff registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("diff"),
    content=(
      #|"diff | 0-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-diff"),
    content=(
      #|"diff | 0-77:- "
    ),
  )
}

///|
test "dockerfile registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("dockerfile"),
    content=(
      #|"dockerfile | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-dockerfile"),
    content=(
      #|"dockerfile | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "dtd registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("dtd"),
    content=(
      #|"dtd | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:number 29-30:- 30-31:- 31-32:- 32-33:number 33-34:- 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-45:tag 45-46:- 46-47:- 47-49:tag 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:- 64-65:- 65-67:tag 67-68:- 68-70:tag 70-71:- 71-73:tag 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("application/xml-dtd"),
    content=(
      #|"dtd | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:number 29-30:- 30-31:- 31-32:- 32-33:number 33-34:- 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-45:tag 45-46:- 46-47:- 47-49:tag 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:- 64-65:- 65-67:tag 67-68:- 68-70:tag 70-71:- 71-73:tag 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "eiffel registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("eiffel"),
    content=(
      #|"eiffel | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-eiffel"),
    content=(
      #|"eiffel | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
}

///|
test "elm registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("elm"),
    content=(
      #|"elm | 0-2:def 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:number 12-13:- 13-14:error 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-elm"),
    content=(
      #|"elm | 0-2:def 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:number 12-13:- 13-14:error 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
}

///|
test "erlang registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("erlang"),
    content=(
      #|"erlang | 0-2:atom 2-3:- 3-6:atom 6-7:- 7-8:atom 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-16:bracket 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:atom 21-22:- 22-23:operator 23-24:operator 24-25:- 25-26:atom 26-27:- 27-28:operator 28-29:operator 29-30:- 30-31:atom 31-32:- 32-33:operator 33-34:operator 34-35:- 35-38:string 38-39:- 39-42:atom 42-43:- 43-44:operator 44-45:atom 45-46:operator 46-47:- 47-48:- 48-49:atom 49-50:- 50-51:- 51-52:- 52-53:atom 53-54:- 54-55:- 55-56:- 56-57:atom 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:atom 67-68:- 68-69:- 69-70:atom 70-71:- 71-73:number 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-erlang"),
    content=(
      #|"erlang | 0-2:atom 2-3:- 3-6:atom 6-7:- 7-8:atom 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-16:bracket 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:atom 21-22:- 22-23:operator 23-24:operator 24-25:- 25-26:atom 26-27:- 27-28:operator 28-29:operator 29-30:- 30-31:atom 31-32:- 32-33:operator 33-34:operator 34-35:- 35-38:string 38-39:- 39-42:atom 42-43:- 43-44:operator 44-45:atom 45-46:operator 46-47:- 47-48:- 48-49:atom 49-50:- 50-51:- 51-52:- 52-53:atom 53-54:- 54-55:- 55-56:- 56-57:atom 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:atom 67-68:- 68-69:- 69-70:atom 70-71:- 71-73:number 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "factor registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("factor"),
    content=(
      #|"factor | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:builtin 29-30:- 30-31:keyword 31-32:- 32-34:variable 34-35:- 35-36:string 36-38:string 38-39:- 39-42:variable 42-43:- 43-46:builtin 46-47:- 47-50:variable 50-51:- 51-54:variable 54-55:- 55-58:builtin 58-59:- 59-64:variable 64-65:- 65-67:variable 67-68:- 68-70:variable 70-71:- 71-74:variable 74-75:- 75-77:variable "
    ),
  )
  debug_inspect(
    tokens("text/x-factor"),
    content=(
      #|"factor | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:builtin 29-30:- 30-31:keyword 31-32:- 32-34:variable 34-35:- 35-36:string 36-38:string 38-39:- 39-42:variable 42-43:- 43-46:builtin 46-47:- 47-50:variable 50-51:- 51-54:variable 54-55:- 55-58:builtin 58-59:- 59-64:variable 64-65:- 65-67:variable 67-68:- 68-70:variable 70-71:- 71-74:variable 74-75:- 75-77:variable "
    ),
  )
}

///|
test "forth registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("forth"),
    content=(
      #|"forth | 0-3:atom 3-7:atom 7-9:atom 9-11:builtin 11-13:number 13-15:builtin 15-17:atom 17-20:atom 20-22:atom 22-25:atom 25-27:atom 27-30:atom 30-32:atom 32-35:builtin 35-39:atom 39-43:atom 43-47:atom 47-51:atom 51-55:atom 55-59:atom 59-65:number 65-68:atom 68-71:atom 71-75:atom 75-77:atom "
    ),
  )
  debug_inspect(
    tokens("text/x-forth"),
    content=(
      #|"forth | 0-3:atom 3-7:atom 7-9:atom 9-11:builtin 11-13:number 13-15:builtin 15-17:atom 17-20:atom 20-22:atom 22-25:atom 25-27:atom 27-30:atom 30-32:atom 32-35:builtin 35-39:atom 39-43:atom 43-47:atom 47-51:atom 51-55:atom 55-59:atom 59-65:number 65-68:atom 68-71:atom 71-75:atom 75-77:atom "
    ),
  )
}

///|
test "gherkin registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("gherkin"),
    content=(
      #|"gherkin | 0-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-feature"),
    content=(
      #|"gherkin | 0-13:- 13-77:comment "
    ),
  )
}

///|
test "groovy registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("groovy"),
    content=(
      #|"groovy | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-groovy"),
    content=(
      #|"groovy | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "haskell-literate registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("haskell-literate"),
    content=(
      #|"haskell-literate | 0-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-literate-haskell"),
    content=(
      #|"haskell-literate | 0-77:comment "
    ),
  )
}

///|
test "haxe registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("haxe"),
    content=(
      #|"haxe | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:meta "
    ),
  )
  debug_inspect(
    tokens("hxml"),
    content=(
      #|"hxml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-haxe"),
    content=(
      #|"haxe | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:meta "
    ),
  )
  debug_inspect(
    tokens("text/x-hxml"),
    content=(
      #|"hxml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-77:comment "
    ),
  )
}

///|
test "http registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("http"),
    content=(
      #|"http | 0-77:error "
    ),
  )
  debug_inspect(
    tokens("message/http"),
    content=(
      #|"http | 0-77:error "
    ),
  )
}

///|
test "jinja2 registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("jinja2"),
    content=(
      #|"jinja2 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:tag 14-15:variable 15-16:variable 16-17:variable 17-18:operator 18-19:operator 19-20:variable 20-21:variable 21-22:variable 22-23:variable 23-24:variable 24-25:variable 25-26:variable 26-27:variable 27-28:variable 28-29:operator 29-30:variable 30-31:variable 31-32:variable 32-33:operator 33-34:variable 34-35:variable 35-36:string 36-37:string 37-38:string 38-39:variable 39-40:string 40-41:string 41-42:string 42-43:variable 43-44:operator 44-45:variable 45-46:operator 46-47:variable 47-48:variable 48-49:variable 49-50:variable 50-51:variable 51-52:variable 52-53:variable 53-54:variable 54-55:variable 55-56:variable 56-57:variable 57-58:variable 58-62:number 62-63:variable 63-64:variable 64-65:variable 65-66:variable 66-67:variable 67-68:variable 68-69:variable 69-70:variable 70-71:variable 71-72:variable 72-73:variable 73-74:variable 74-75:variable 75-76:variable 76-77:variable "
    ),
  )
  debug_inspect(
    tokens("text/jinja2"),
    content=(
      #|"jinja2 | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:tag 14-15:variable 15-16:variable 16-17:variable 17-18:operator 18-19:operator 19-20:variable 20-21:variable 21-22:variable 22-23:variable 23-24:variable 24-25:variable 25-26:variable 26-27:variable 27-28:variable 28-29:operator 29-30:variable 30-31:variable 31-32:variable 32-33:operator 33-34:variable 34-35:variable 35-36:string 36-37:string 37-38:string 38-39:variable 39-40:string 40-41:string 41-42:string 42-43:variable 43-44:operator 44-45:variable 45-46:operator 46-47:variable 47-48:variable 48-49:variable 49-50:variable 50-51:variable 51-52:variable 52-53:variable 53-54:variable 54-55:variable 55-56:variable 56-57:variable 57-58:variable 58-62:number 62-63:variable 63-64:variable 64-65:variable 65-66:variable 66-67:variable 67-68:variable 68-69:variable 69-70:variable 70-71:variable 71-72:variable 72-73:variable 73-74:variable 74-75:variable 75-76:variable 76-77:variable "
    ),
  )
}

///|
test "mscgen registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("mscgen"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:base 3-6:keyword 6-7:base 7-8:base 8-9:base 9-10:operator 10-11:base 11-12:base 12-13:base 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mscgen"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:base 3-6:keyword 6-7:base 7-8:base 8-9:base 9-10:operator 10-11:base 11-12:base 12-13:base 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-xu"),
    content=(
      #|"mscgen | 0-2:keyword 2-3:base 3-6:keyword 6-7:base 7-8:base 8-9:base 9-10:operator 10-11:base 11-12:base 12-13:base 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-msgenny"),
    content=(
      #|"mscgen | 0-1:base 1-2:base 2-3:base 3-4:base 4-5:base 5-6:base 6-7:base 7-8:base 8-9:base 9-10:operator 10-11:base 11-12:base 12-13:base 13-77:comment "
    ),
  )
}

///|
test "mumps registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("mumps"),
    content=(
      #|"mumps | 0-2:tag 2-3:error 3-6:variable 6-7:error 7-8:variable 8-9:error 9-10:operator 10-11:error 11-12:number 12-13:error 13-14:operator 14-15:error 15-16:variable 16-17:error 17-18:operator 18-19:operator 19-20:error 20-21:variable 21-22:error 22-23:operator 23-24:operator 24-25:error 25-26:variable 26-27:error 27-28:operator 28-29:operator 29-30:error 30-31:variable 31-32:error 32-33:operator 33-34:operator 34-35:error 35-36:string 36-37:variable 37-38:string 38-39:error 39-40:operator 40-41:variable-2 41-42:operator 42-43:error 43-44:operator 44-45:variable 45-46:operator 46-47:error 47-48:error 48-49:variable 49-50:error 50-51:error 51-52:operator 52-53:variable 53-54:operator 54-55:error 55-56:bracket 56-57:variable-2 57-58:bracket 58-59:error 59-64:number 64-65:error 65-66:- 66-67:variable 67-68:error 68-69:string-2 69-70:variable 70-71:error 71-73:builtin 73-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mumps"),
    content=(
      #|"mumps | 0-2:tag 2-3:error 3-6:variable 6-7:error 7-8:variable 8-9:error 9-10:operator 10-11:error 11-12:number 12-13:error 13-14:operator 14-15:error 15-16:variable 16-17:error 17-18:operator 18-19:operator 19-20:error 20-21:variable 21-22:error 22-23:operator 23-24:operator 24-25:error 25-26:variable 26-27:error 27-28:operator 28-29:operator 29-30:error 30-31:variable 31-32:error 32-33:operator 33-34:operator 34-35:error 35-36:string 36-37:variable 37-38:string 38-39:error 39-40:operator 40-41:variable-2 41-42:operator 42-43:error 43-44:operator 44-45:variable 45-46:operator 46-47:error 47-48:error 48-49:variable 49-50:error 50-51:error 51-52:operator 52-53:variable 53-54:operator 54-55:error 55-56:bracket 56-57:variable-2 57-58:bracket 58-59:error 59-64:number 64-65:error 65-66:- 66-67:variable 67-68:error 68-69:string-2 69-70:variable 70-71:error 71-73:builtin 73-77:comment "
    ),
  )
}

///|
test "nginx registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("nginx"),
    content=(
      #|"nginx | 0-6:tag 6-7:- 7-9:tag 9-10:- 10-11:- 11-13:tag 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-nginx-conf"),
    content=(
      #|"nginx | 0-6:tag 6-7:- 7-9:tag 9-10:- 10-11:- 11-13:tag 13-77:comment "
    ),
  )
}

///|
test "ntriples registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("ntriples"),
    content=(
      #|"ntriples | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:variable-2 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-46:variable 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-71:string-2 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "octave registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("octave"),
    content=(
      #|"octave | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-octave"),
    content=(
      #|"octave | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "powershell registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("powershell"),
    content=(
      #|"powershell | 0-2:identifier 2-3:- 3-6:identifier 6-7:- 7-8:identifier 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("application/x-powershell"),
    content=(
      #|"powershell | 0-2:identifier 2-3:- 3-6:identifier 6-7:- 7-8:identifier 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "properties registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("properties"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:def 3-4:def 4-5:def 5-6:def 6-7:def 7-8:def 8-9:def 9-10:- 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:quote 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:- 66-67:quote 67-68:quote 68-69:quote 69-70:quote 70-71:quote 71-72:quote 72-73:quote 73-74:quote 74-75:quote 75-76:quote 76-77:quote "
    ),
  )
  debug_inspect(
    tokens("text/x-properties"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:def 3-4:def 4-5:def 5-6:def 6-7:def 7-8:def 8-9:def 9-10:- 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:quote 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:- 66-67:quote 67-68:quote 68-69:quote 69-70:quote 70-71:quote 71-72:quote 72-73:quote 73-74:quote 74-75:quote 75-76:quote 76-77:quote "
    ),
  )
  debug_inspect(
    tokens("text/x-ini"),
    content=(
      #|"properties | 0-1:def 1-2:def 2-3:def 3-4:def 4-5:def 5-6:def 6-7:def 7-8:def 8-9:def 9-10:- 10-11:quote 11-12:quote 12-13:quote 13-14:quote 14-15:quote 15-16:quote 16-17:quote 17-18:quote 18-19:quote 19-20:quote 20-21:quote 21-22:quote 22-23:quote 23-24:quote 24-25:quote 25-26:quote 26-27:quote 27-28:quote 28-29:quote 29-30:quote 30-31:quote 31-32:quote 32-33:quote 33-34:quote 34-35:quote 35-36:quote 36-37:quote 37-38:quote 38-39:quote 39-40:quote 40-41:quote 41-42:quote 42-43:quote 43-44:quote 44-45:quote 45-46:quote 46-47:quote 47-48:quote 48-49:quote 49-50:quote 50-51:quote 51-52:quote 52-53:quote 53-54:quote 54-55:quote 55-56:quote 56-57:quote 57-58:quote 58-59:quote 59-60:quote 60-61:quote 61-62:quote 62-63:quote 63-64:quote 64-65:quote 65-66:- 66-67:quote 67-68:quote 68-69:quote 69-70:quote 70-71:quote 71-72:quote 72-73:quote 73-74:quote 74-75:quote 75-76:quote 76-77:quote "
    ),
  )
}

///|
test "puppet registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("puppet"),
    content=(
      #|"puppet | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-puppet"),
    content=(
      #|"puppet | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "q registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("q"),
    content=(
      #|"q | 0-2:variable 2-3:whitespace 3-6:variable 6-7:whitespace 7-8:variable 8-9:whitespace 9-10:- 10-11:whitespace 11-12:number 12-13:whitespace 13-14:- 14-15:whitespace 15-16:variable 16-17:whitespace 17-18:- 18-19:- 19-20:whitespace 20-21:variable 21-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-q"),
    content=(
      #|"q | 0-2:variable 2-3:whitespace 3-6:variable 6-7:whitespace 7-8:variable 8-9:whitespace 9-10:- 10-11:whitespace 11-12:number 12-13:whitespace 13-14:- 14-15:whitespace 15-16:variable 16-17:whitespace 17-18:- 18-19:- 19-20:whitespace 20-21:variable 21-77:comment "
    ),
  )
}

///|
test "sas registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("sas"),
    content=(
      #|"sas | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:- 21-22:- 22-23:operator 23-24:operator 24-25:- 25-26:- 26-27:- 27-29:comment 29-30:- 30-34:comment 34-35:- 35-36:string 36-38:string 38-39:- 39-40:string 40-42:string 42-43:- 43-44:operator 44-45:- 45-46:operator 46-47:- 47-48:operator 48-49:- 49-50:operator 50-51:- 51-52:operator 52-53:- 53-54:operator 54-55:- 55-56:operator 56-57:- 57-58:operator 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:- 67-68:- 68-70:- 70-71:- 71-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-sas"),
    content=(
      #|"sas | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:- 21-22:- 22-23:operator 23-24:operator 24-25:- 25-26:- 26-27:- 27-29:comment 29-30:- 30-34:comment 34-35:- 35-36:string 36-38:string 38-39:- 39-40:string 40-42:string 42-43:- 43-44:operator 44-45:- 45-46:operator 46-47:- 47-48:operator 48-49:- 49-50:operator 50-51:- 51-52:operator 52-53:- 53-54:operator 54-55:- 55-56:operator 56-57:- 57-58:operator 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:- 67-68:- 68-70:- 70-71:- 71-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "scheme registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("scheme"),
    content=(
      #|"scheme | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:variable 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:variable 29-30:- 30-31:variable 31-32:- 32-34:variable 34-35:- 35-36:string 36-38:string 38-39:- 39-41:atom 41-42:atom 42-43:- 43-46:variable 46-47:- 47-49:variable 49-50:variable 50-51:- 51-52:bracket 52-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-64:number 64-65:- 65-67:variable 67-68:- 68-70:variable 70-71:- 71-73:variable 73-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-scheme"),
    content=(
      #|"scheme | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:variable 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:variable 19-20:- 20-21:variable 21-22:- 22-24:variable 24-25:- 25-26:variable 26-27:- 27-29:variable 29-30:- 30-31:variable 31-32:- 32-34:variable 34-35:- 35-36:string 36-38:string 38-39:- 39-41:atom 41-42:atom 42-43:- 43-46:variable 46-47:- 47-49:variable 49-50:variable 50-51:- 51-52:bracket 52-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-64:number 64-65:- 65-67:variable 67-68:- 68-70:variable 70-71:- 71-73:variable 73-77:comment "
    ),
  )
}

///|
test "sieve registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("sieve"),
    content=(
      #|"sieve | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("application/sieve"),
    content=(
      #|"sieve | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "smalltalk registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("smalltalk"),
    content=(
      #|"smalltalk | 0-2:variable 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:meta 14-15:- 15-16:- 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-24:operator 24-25:- 25-26:variable 26-27:- 27-29:operator 29-30:- 30-31:variable 31-32:- 32-34:operator 34-35:- 35-38:comment 38-39:- 39-42:string 42-43:- 43-44:operator 44-45:variable 45-46:operator 46-47:- 47-48:bracket 48-49:variable 49-50:bracket 50-51:- 51-52:bracket 52-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-60:number 60-61:operator 61-64:number 64-65:- 65-66:operator 66-67:variable 67-68:- 68-69:operator 69-70:variable 70-71:- 71-73:string-2 73-74:operator 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-stsrc"),
    content=(
      #|"smalltalk | 0-2:variable 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:meta 14-15:- 15-16:- 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-24:operator 24-25:- 25-26:variable 26-27:- 27-29:operator 29-30:- 30-31:variable 31-32:- 32-34:operator 34-35:- 35-38:comment 38-39:- 39-42:string 42-43:- 43-44:operator 44-45:variable 45-46:operator 46-47:- 47-48:bracket 48-49:variable 49-50:bracket 50-51:- 51-52:bracket 52-53:variable 53-54:bracket 54-55:- 55-56:bracket 56-57:variable 57-58:bracket 58-59:- 59-60:number 60-61:operator 61-64:number 64-65:- 65-66:operator 66-67:variable 67-68:- 68-69:operator 69-70:variable 70-71:- 71-73:string-2 73-74:operator 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "solr registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("solr"),
    content=(
      #|"solr | 0-2:string 2-3:- 3-6:string 6-7:- 7-8:string 8-9:- 9-10:string 10-11:- 11-12:number 12-13:- 13-14:string 14-15:- 15-16:string 16-17:- 17-18:operator negative 18-19:operator negative 19-20:- 20-21:string 21-22:- 22-24:string 24-25:- 25-26:string 26-27:- 27-28:string 28-29:operator 29-30:- 30-31:string 31-32:- 32-33:operator 33-34:string 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-46:string 46-47:- 47-48:- 48-49:string 49-50:- 50-51:- 51-52:- 52-53:string 53-54:- 54-55:- 55-56:- 56-57:string 57-58:- 58-59:- 59-64:string 64-65:- 65-66:- 66-67:string 67-68:- 68-70:string 70-71:- 71-74:string 74-75:- 75-77:string "
    ),
  )
  debug_inspect(
    tokens("text/x-solr"),
    content=(
      #|"solr | 0-2:string 2-3:- 3-6:string 6-7:- 7-8:string 8-9:- 9-10:string 10-11:- 11-12:number 12-13:- 13-14:string 14-15:- 15-16:string 16-17:- 17-18:operator negative 18-19:operator negative 19-20:- 20-21:string 21-22:- 22-24:string 24-25:- 25-26:string 26-27:- 27-28:string 28-29:operator 29-30:- 30-31:string 31-32:- 32-33:operator 33-34:string 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-46:string 46-47:- 47-48:- 48-49:string 49-50:- 50-51:- 51-52:- 52-53:string 53-54:- 54-55:- 55-56:- 56-57:string 57-58:- 58-59:- 59-64:string 64-65:- 65-66:- 66-67:string 67-68:- 68-70:string 70-71:- 71-74:string 74-75:- 75-77:string "
    ),
  )
}

///|
test "spreadsheet registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("spreadsheet"),
    content=(
      #|"spreadsheet | 0-2:variable-2 2-3:- 3-6:variable-2 6-7:- 7-8:variable-2 8-9:- 9-10:atom 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable-2 16-17:- 17-18:atom 18-19:atom 19-20:- 20-21:variable-2 21-22:- 22-23:atom 23-24:atom 24-25:- 25-26:variable-2 26-27:- 27-28:atom 28-29:atom 29-30:- 30-31:variable-2 31-32:- 32-33:atom 33-34:atom 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-44:atom 44-45:variable-2 45-46:- 46-47:- 47-48:bracket 48-49:variable-2 49-50:bracket 50-51:- 51-52:bracket 52-53:operator 53-54:bracket 54-55:- 55-56:bracket 56-57:variable-2 57-58:bracket 58-59:- 59-60:number 60-61:atom 61-64:error 64-65:- 65-66:operator 66-67:variable-2 67-68:- 68-69:- 69-70:variable-2 70-71:- 71-72:builtin 72-73:variable-2 73-74:atom 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-spreadsheet"),
    content=(
      #|"spreadsheet | 0-2:variable-2 2-3:- 3-6:variable-2 6-7:- 7-8:variable-2 8-9:- 9-10:atom 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable-2 16-17:- 17-18:atom 18-19:atom 19-20:- 20-21:variable-2 21-22:- 22-23:atom 23-24:atom 24-25:- 25-26:variable-2 26-27:- 27-28:atom 28-29:atom 29-30:- 30-31:variable-2 31-32:- 32-33:atom 33-34:atom 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-44:atom 44-45:variable-2 45-46:- 46-47:- 47-48:bracket 48-49:variable-2 49-50:bracket 50-51:- 51-52:bracket 52-53:operator 53-54:bracket 54-55:- 55-56:bracket 56-57:variable-2 57-58:bracket 58-59:- 59-60:number 60-61:atom 61-64:error 64-65:- 65-66:operator 66-67:variable-2 67-68:- 68-69:- 69-70:variable-2 70-71:- 71-72:builtin 72-73:variable-2 73-74:atom 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "stex registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("stex"),
    content=(
      #|"stex | 0-2:- 2-6:- 6-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-16:- 16-19:- 19-21:- 21-22:- 22-23:- 23-24:- 24-26:- 26-27:- 27-28:- 28-29:- 29-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-45:- 45-46:- 46-47:- 47-48:bracket 48-49:- 49-50:bracket 50-51:- 51-52:bracket 52-53:- 53-54:bracket 54-55:- 55-57:- 57-58:- 58-60:- 60-64:- 64-65:- 65-67:- 67-68:- 68-70:- 70-71:- 71-72:keyword 72-73:variable-2 73-74:- 74-75:- 75-76:error 76-77:error "
    ),
  )
  debug_inspect(
    tokens("text/x-stex"),
    content=(
      #|"stex | 0-2:- 2-6:- 6-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-16:- 16-19:- 19-21:- 21-22:- 22-23:- 23-24:- 24-26:- 26-27:- 27-28:- 28-29:- 29-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-45:- 45-46:- 46-47:- 47-48:bracket 48-49:- 49-50:bracket 50-51:- 51-52:bracket 52-53:- 53-54:bracket 54-55:- 55-57:- 57-58:- 58-60:- 60-64:- 64-65:- 65-67:- 67-68:- 68-70:- 70-71:- 71-72:keyword 72-73:variable-2 73-74:- 74-75:- 75-76:error 76-77:error "
    ),
  )
  debug_inspect(
    tokens("text/x-latex"),
    content=(
      #|"stex | 0-2:- 2-6:- 6-8:- 8-9:- 9-10:- 10-12:- 12-13:- 13-14:- 14-16:- 16-19:- 19-21:- 21-22:- 22-23:- 23-24:- 24-26:- 26-27:- 27-28:- 28-29:- 29-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-45:- 45-46:- 46-47:- 47-48:bracket 48-49:- 49-50:bracket 50-51:- 51-52:bracket 52-53:- 53-54:bracket 54-55:- 55-57:- 57-58:- 58-60:- 60-64:- 64-65:- 65-67:- 67-68:- 68-70:- 70-71:- 71-72:keyword 72-73:variable-2 73-74:- 74-75:- 75-76:error 76-77:error "
    ),
  )
}

///|
test "tcl registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("tcl"),
    content=(
      #|"tcl | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:comment 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-tcl"),
    content=(
      #|"tcl | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:comment 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "textile registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("textile"),
    content=(
      #|"textile | 0-9:- 9-10:- 10-17:- 17-19:- 19-28:- 28-29:- 29-32:- 32-33:- 33-35:- 35-36:- 36-37:- 37-38:- 38-43:- 43-44:- 44-51:- 51-52:- 52-55:- 55-58:tag 58-68:- 68-69:- 69-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-textile"),
    content=(
      #|"textile | 0-9:- 9-10:- 10-17:- 17-19:- 19-28:- 28-29:- 29-32:- 32-33:- 33-35:- 35-36:- 36-37:- 37-38:- 38-43:- 43-44:- 44-51:- 51-52:- 52-55:- 55-58:tag 58-68:- 68-69:- 69-77:- "
    ),
  )
}

///|
test "tiddlywiki registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("tiddlywiki"),
    content=(
      #|"tiddlywiki | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:brace 19-20:- 20-21:- 21-22:- 22-77:em "
    ),
  )
  debug_inspect(
    tokens("text/x-tiddlywiki"),
    content=(
      #|"tiddlywiki | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:brace 19-20:- 20-21:- 21-22:- 22-77:em "
    ),
  )
}

///|
test "tiki registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("tiki"),
    content=(
      #|"tiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:error tw-deleted "
    ),
  )
  debug_inspect(
    tokens("text/tiki"),
    content=(
      #|"tiki | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:error tw-deleted "
    ),
  )
}

///|
test "toml registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("toml"),
    content=(
      #|"toml | 0-2:property 2-3:- 3-6:property 6-7:- 7-8:property 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-toml"),
    content=(
      #|"toml | 0-2:property 2-3:- 3-6:property 6-7:- 7-8:property 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "troff registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("troff"),
    content=(
      #|"troff | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-45:- 45-46:- 46-47:- 47-49:- 49-50:- 50-51:- 51-53:- 53-54:- 54-55:- 55-57:- 57-58:- 58-59:- 59-60:- 60-64:- 64-65:- 65-67:- 67-68:- 68-70:- 70-71:- 71-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "velocity registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("velocity"),
    content=(
      #|"velocity | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:operator 19-20:- 20-21:- 21-22:- 22-24:operator 24-25:- 25-26:- 26-27:- 27-29:operator 29-30:- 30-31:- 31-32:- 32-34:operator 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-44:operator 44-45:- 45-46:operator 46-47:- 47-48:- 48-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:- 67-68:- 68-70:- 70-71:- 71-73:builtin 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/velocity"),
    content=(
      #|"velocity | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:operator 19-20:- 20-21:- 21-22:- 22-24:operator 24-25:- 25-26:- 26-27:- 27-29:operator 29-30:- 30-31:- 31-32:- 32-34:operator 34-35:- 35-36:- 36-37:- 37-38:- 38-39:- 39-41:- 41-42:- 42-43:- 43-44:operator 44-45:- 45-46:operator 46-47:- 47-48:- 48-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:- 67-68:- 68-70:- 70-71:- 71-73:builtin 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "vhdl registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("vhdl"),
    content=(
      #|"vhdl | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:operator 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-vhdl"),
    content=(
      #|"vhdl | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:operator 14-15:- 15-16:variable 16-17:- 17-77:comment "
    ),
  )
}

///|
test "wast registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("wast"),
    content=(
      #|"wast | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-73:variable-2 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/webassembly"),
    content=(
      #|"wast | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-40:- 40-41:- 41-42:- 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-73:variable-2 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "xquery registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("xquery"),
    content=(
      #|"xquery | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:atom 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-18:keyword 18-19:keyword 19-20:- 20-21:variable 21-22:- 22-23:keyword 23-24:keyword 24-25:- 25-26:variable 26-27:- 27-28:keyword 28-29:keyword 29-30:- 30-31:variable 31-32:- 32-33:keyword 33-34:keyword 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-46:tag 46-47:- 47-48:- 48-49:variable 49-50:- 50-51:- 51-52:variable 52-53:variable 53-54:variable 54-55:- 55-56:variable 56-57:variable 57-58:variable 58-59:- 59-60:variable 60-61:variable 61-62:variable 62-63:variable 63-64:variable 64-65:- 65-66:variable 66-67:variable 67-68:- 68-69:variable 69-70:variable 70-71:- 71-72:variable 72-73:variable 73-74:variable 74-75:- 75-76:variable 76-77:variable "
    ),
  )
  debug_inspect(
    tokens("application/xquery"),
    content=(
      #|"xquery | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:keyword 10-11:- 11-12:atom 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-18:keyword 18-19:keyword 19-20:- 20-21:variable 21-22:- 22-23:keyword 23-24:keyword 24-25:- 25-26:variable 26-27:- 27-28:keyword 28-29:keyword 29-30:- 30-31:variable 31-32:- 32-33:keyword 33-34:keyword 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-46:tag 46-47:- 47-48:- 48-49:variable 49-50:- 50-51:- 51-52:variable 52-53:variable 53-54:variable 54-55:- 55-56:variable 56-57:variable 57-58:variable 58-59:- 59-60:variable 60-61:variable 61-62:variable 62-63:variable 63-64:variable 64-65:- 65-66:variable 66-67:variable 67-68:- 68-69:variable 69-70:variable 70-71:- 71-72:variable 72-73:variable 73-74:variable 74-75:- 75-76:variable 76-77:variable "
    ),
  )
}

///|
test "yacas registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("yacas"),
    content=(
      #|"yacas | 0-2:variable-2 2-3:- 3-6:variable-2 6-7:- 7-8:variable-2 8-9:- 9-10:operator 10-11:- 11-14:qualifier 14-15:- 15-16:variable-2 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:variable-2 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-yacas"),
    content=(
      #|"yacas | 0-2:variable-2 2-3:- 3-6:variable-2 6-7:- 7-8:variable-2 8-9:- 9-10:operator 10-11:- 11-14:qualifier 14-15:- 15-16:variable-2 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:variable-2 21-22:- 22-77:comment "
    ),
  )
}

///|
test "yaml registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/yaml"),
    content=(
      #|"yaml | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-77:comment "
    ),
  )
}

///|
test "z80 registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("z80"),
    content=(
      #|"z80 | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-42:number 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-64:def 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-z80"),
    content=(
      #|"z80 | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-42:number 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-64:def 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-ez80"),
    content=(
      #|"z80 | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:- 33-34:- 34-35:- 35-38:string 38-39:- 39-42:number 42-43:- 43-44:- 44-45:- 45-46:- 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-77:comment "
    ),
  )
}

///|
test "MIME aliases registered in loops resolve to their mode" {
  let aliases = [
    (
      "asciiarmor",
      [
        "application/pgp", "application/pgp-encrypted", "application/pgp-keys", "application/pgp-signature",
      ],
    ),
    (
      "coffeescript",
      [
        "application/vnd.coffeescript", "text/x-coffeescript", "text/coffeescript",
      ],
    ),
    (
      "ntriples",
      ["application/n-triples", "application/n-quads", "text/n-triples"],
    ),
    ("troff", ["text/troff", "text/x-troff", "application/x-troff"]),
  ]
  for entry in aliases {
    let (mode, mimes) = entry
    let expected = tokens(mode)
    for mime in mimes {
      assert_eq(tokens(mime), expected, msg=mime)
    }
  }
}

///|
test "clike registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("clike"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-csrc"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-c++src"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-java"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-csharp"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-kotlin"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-scala"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:operator 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-php"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("application/dart"),
    content=(
      #|"clike | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("dart"),
    content=(
      #|"dart | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:variable 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "css registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("css"),
    content=(
      #|"css | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:tag 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:tag 16-17:- 17-19:variable-2 19-20:- 20-21:tag 21-22:- 22-23:- 23-24:- 24-25:- 25-26:tag 26-27:- 27-34:comment 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-44:- 44-45:tag 45-46:- 46-47:- 47-48:- 48-49:property error 49-50:- 50-51:- 51-52:- 52-53:tag 53-54:- 54-55:- 55-56:- 56-57:tag 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:variable-3 67-68:- 68-70:def 70-71:- 71-72:- 72-73:tag 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/css"),
    content=(
      #|"css | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:tag 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:tag 16-17:- 17-19:variable-2 19-20:- 20-21:tag 21-22:- 22-23:- 23-24:- 24-25:- 25-26:tag 26-27:- 27-34:comment 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-44:- 44-45:tag 45-46:- 46-47:- 47-48:- 48-49:property error 49-50:- 50-51:- 51-52:- 52-53:tag 53-54:- 54-55:- 55-56:- 56-57:tag 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:variable-3 67-68:- 68-70:def 70-71:- 71-72:- 72-73:tag 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-scss"),
    content=(
      #|"css | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:tag 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:tag 16-17:- 17-19:variable-2 19-20:- 20-21:tag 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-less"),
    content=(
      #|"css | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:tag 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:tag 16-17:- 17-19:variable-2 19-20:- 20-21:tag 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-gss"),
    content=(
      #|"css | 0-2:tag 2-3:- 3-6:tag 6-7:- 7-8:tag 8-9:- 9-10:- 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:tag 16-17:- 17-19:variable-2 19-20:- 20-21:tag 21-22:- 22-23:- 23-24:- 24-25:- 25-26:tag 26-27:- 27-34:comment 34-35:- 35-38:string 38-39:- 39-42:string 42-43:- 43-44:- 44-45:tag 45-46:- 46-47:- 47-48:- 48-49:property error 49-50:- 50-51:- 51-52:- 52-53:tag 53-54:- 54-55:- 55-56:- 56-57:tag 57-58:- 58-59:- 59-64:number 64-65:- 65-66:- 66-67:variable-3 67-68:- 68-70:def 70-71:- 71-72:- 72-73:tag 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "django registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("django"),
    content=(
      #|"django | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-django"),
    content=(
      #|"django | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
}

///|
test "gfm registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("gfm"),
    content=(
      #|"gfm | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-gfm"),
    content=(
      #|"gfm | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}

///|
test "htmlmixed registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("htmlmixed"),
    content=(
      #|"htmlmixed | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("text/html"),
    content=(
      #|"htmlmixed | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
}

///|
test "javascript registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("javascript"),
    content=(
      #|"javascript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/javascript"),
    content=(
      #|"javascript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("application/json"),
    content=(
      #|"javascript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("application/ld+json"),
    content=(
      #|"javascript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/typescript"),
    content=(
      #|"javascript | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "jsx registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("jsx"),
    content=(
      #|"jsx | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/jsx"),
    content=(
      #|"jsx | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/typescript-jsx"),
    content=(
      #|"jsx | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "markdown registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("markdown"),
    content=(
      #|"markdown | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("text/markdown"),
    content=(
      #|"markdown | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-markdown"),
    content=(
      #|"markdown | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-19:- 19-20:- 20-21:- 21-22:- 22-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
}

///|
test "moonbit registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("moonbit"),
    content=(
      #|"moonbit | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-moonbit"),
    content=(
      #|"moonbit | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "jasmin registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("jasmin"),
    content=(
      #|"jasmin | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:variable 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-jasmin"),
    content=(
      #|"jasmin | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:builtin 14-15:- 15-16:variable 16-17:- 17-18:operator 18-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "rocq registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("rocq"),
    content=(
      #|"rocq | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-24:operator 24-25:- 25-26:variable 26-27:- 27-29:operator 29-30:- 30-31:variable 31-32:- 32-34:operator 34-35:- 35-38:string 38-39:- 39-40:- 40-42:variable 42-43:- 43-44:operator 44-45:variable 45-46:operator 46-47:- 47-48:- 48-49:variable 49-50:- 50-51:- 51-52:- 52-53:variable 53-54:- 54-55:- 55-56:- 56-57:variable 57-58:- 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:variable 67-68:- 68-69:operator 69-70:variable 70-71:- 71-72:operator 72-73:variable 73-74:- 74-75:- 75-77:operator "
    ),
  )
  debug_inspect(
    tokens("text/x-rocq"),
    content=(
      #|"rocq | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-24:operator 24-25:- 25-26:variable 26-27:- 27-29:operator 29-30:- 30-31:variable 31-32:- 32-34:operator 34-35:- 35-38:string 38-39:- 39-40:- 40-42:variable 42-43:- 43-44:operator 44-45:variable 45-46:operator 46-47:- 47-48:- 48-49:variable 49-50:- 50-51:- 51-52:- 52-53:variable 53-54:- 54-55:- 55-56:- 56-57:variable 57-58:- 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:variable 67-68:- 68-69:operator 69-70:variable 70-71:- 71-72:operator 72-73:variable 73-74:- 74-75:- 75-77:operator "
    ),
  )
  debug_inspect(
    tokens("text/x-coq"),
    content=(
      #|"rocq | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-24:operator 24-25:- 25-26:variable 26-27:- 27-29:operator 29-30:- 30-31:variable 31-32:- 32-34:operator 34-35:- 35-38:string 38-39:- 39-40:- 40-42:variable 42-43:- 43-44:operator 44-45:variable 45-46:operator 46-47:- 47-48:- 48-49:variable 49-50:- 50-51:- 51-52:- 52-53:variable 53-54:- 54-55:- 55-56:- 56-57:variable 57-58:- 58-59:- 59-64:number 64-65:- 65-66:operator 66-67:variable 67-68:- 68-69:operator 69-70:variable 70-71:- 71-72:operator 72-73:variable 73-74:- 74-75:- 75-77:operator "
    ),
  )
}

///|
test "php registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("php"),
    content=(
      #|"php | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("application/x-httpd-php"),
    content=(
      #|"php | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("application/x-httpd-php-open"),
    content=(
      #|"php | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "python registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("python"),
    content=(
      #|"python | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-python"),
    content=(
      #|"python | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-cython"),
    content=(
      #|"python | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
}

///|
test "rust registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("rust"),
    content=(
      #|"rust | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-rustsrc"),
    content=(
      #|"rust | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/rust"),
    content=(
      #|"rust | 0-2:variable 2-3:- 3-6:variable 6-7:- 7-8:variable 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:variable 16-17:- 17-19:operator 19-20:- 20-21:variable 21-22:- 22-77:comment "
    ),
  )
}

///|
test "sql registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("sql"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-sql"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mysql"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-pgsql"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:operator 14-15:- 15-16:keyword 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-sqlite"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-mssql"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:comment "
    ),
  )
  debug_inspect(
    tokens("text/x-trino"),
    content=(
      #|"sql | 0-2:- 2-3:- 3-6:- 6-7:- 7-8:- 8-9:- 9-10:operator 10-11:- 11-12:number 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-77:comment "
    ),
  )
}

///|
test "tornado registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("tornado"),
    content=(
      #|"tornado | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-48:- 48-77:- "
    ),
  )
  debug_inspect(
    tokens("text/x-tornado"),
    content=(
      #|"tornado | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-48:- 48-77:- "
    ),
  )
}

///|
test "xml registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("xml"),
    content=(
      #|"xml | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("text/xml"),
    content=(
      #|"xml | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
  debug_inspect(
    tokens("application/xml"),
    content=(
      #|"xml | 0-43:- 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-77:- "
    ),
  )
}

///|
test "yaml-frontmatter registers and tokenizes the same on every target" {
  debug_inspect(
    tokens("yaml-frontmatter"),
    content=(
      #|"yaml-frontmatter | 0-1:- 1-2:- 2-3:- 3-4:- 4-5:- 5-6:- 6-7:- 7-8:- 8-9:- 9-10:- 10-11:- 11-12:- 12-13:- 13-14:- 14-15:- 15-16:- 16-17:- 17-18:- 18-19:- 19-20:- 20-21:- 21-22:- 22-23:- 23-24:- 24-25:- 25-26:- 26-27:- 27-28:- 28-29:- 29-30:- 30-31:- 31-32:- 32-33:em 33-34:em 34-35:em 35-36:em 36-37:em 37-38:em 38-39:em 39-40:em 40-41:em 41-42:em 42-43:em 43-44:tag bracket 44-45:tag 45-46:tag bracket 46-47:- 47-48:- 48-49:- 49-50:- 50-51:- 51-52:- 52-53:- 53-54:- 54-55:- 55-56:- 56-57:- 57-58:- 58-59:- 59-60:- 60-61:- 61-62:- 62-63:- 63-64:- 64-65:- 65-66:- 66-67:- 67-68:- 68-69:- 69-70:- 70-71:- 71-72:- 72-73:- 73-74:- 74-75:- 75-76:- 76-77:- "
    ),
  )
}
