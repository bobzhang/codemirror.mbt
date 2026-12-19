///|
fn show(source : String) -> String {
  @syntax.render(source, @lua.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|#!/usr/bin/env lua
        #|--[==[ long
        #|comment ]] ]==] local t <const> = {}
        #|function M.util:new(o, ...)
        #|  local s = [[raw
        #|]=] still]] .. "a\tb\z
        #|     c" .. string.format('%d', 0x1p4)
        #|  for i, v in ipairs(t) do self:add(v) end
        #|  goto done; ::done::
        #|  return setmetatable(o or {}, self), #t, require "x"
        #|end
      ),
    ),
    content=(
      #|1|[meta #!/usr/bin/env lua]
      #|2|[comment --[==[ long]
      #|3|[comment comment ]] ]==]] [keyword local] [variable+declaration t] [attribute <const>] [operator =] [punctuation {}]
      #|4|[keyword function] [variable M][punctuation .][property util][punctuation :][function+declaration new][punctuation (][variable o][punctuation ,] [punctuation ...)]
      #|5|  [keyword local] [variable+declaration s] [operator =] [string [[raw]
      #|6|[string ]=] still]]] [operator ..] [string "a][escape \t][string b][escape \z]
      #|7|[string      c"] [operator ..] [variable+builtin string][punctuation .][function format][punctuation (][string '%d'][punctuation ,] [number 0x1p4][punctuation )]
      #|8|  [keyword for] [variable+declaration i][punctuation ,] [variable+declaration v] [keyword in] [function+builtin ipairs][punctuation (][variable t][punctuation )] [keyword do] [variable+builtin self][punctuation :][function add][punctuation (][variable v][punctuation )] [keyword end]
      #|9|  [keyword goto] [variable done][punctuation ;] [meta ::done::]
      #|10|  [keyword return] [function+builtin setmetatable][punctuation (][variable o] [keyword or] [punctuation {},] [variable+builtin self][punctuation ),] [operator #][variable t][punctuation ,] [function+builtin require] [string "x"]
      #|11|[keyword end]
      #|
    ),
  )
}
