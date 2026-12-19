///|
test "review: interpolation inside multi-line strings across lines" {
  inspect(
    show(
      (
        #|let s = #"""
        #|  \( """
        #|  inner
        #|  """ )
        #|  """#
        #|let a = 1
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration s] [operator =] [string #"""]
      #|2|[string   \( """]
      #|3|[string   inner]
      #|4|[string   """ )]
      #|5|[string   """#]
      #|6|[keyword let] [variable+declaration a] [operator =] [number 1]
      #|
    ),
  )
  inspect(
    show(
      (
        #|let s = """
        #|  \( /* note
        #|  */ )
        #|  """
        #|let a = 1
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration s] [operator =] [string """]
      #|2|[string   ][escape \(] [comment /* note]
      #|3|[string   */ )]
      #|4|[string   """]
      #|5|[keyword let] [variable+declaration a] [operator =] [number 1]
      #|
    ),
  )
}

///|
test "review: control flow conditions and generic functions" {
  inspect(
    show(
      (
        #|if flag {
        #|while running {
        #|for x in items {
        #|switch state {
        #|guard ok else {
        #|func id<T>(_ x: T) -> T { x }
        #|items.forEach { print($0) }
      ),
    ),
    content=(
      #|1|[keyword if] [variable flag] [punctuation {]
      #|2|[keyword while] [variable running] [punctuation {]
      #|3|[keyword for] [variable x] [keyword in] [variable items] [punctuation {]
      #|4|[keyword switch] [variable state] [punctuation {]
      #|5|[keyword guard] [variable ok] [keyword else] [punctuation {]
      #|6|[keyword func] [function+declaration id][punctuation <][type T][punctuation >(][keyword _] [variable x][punctuation :] [type T][punctuation )] [operator ->] [type T] [punctuation {] [variable x] [punctuation }]
      #|7|[variable items][punctuation .][function forEach] [punctuation {] [function print][punctuation (][variable $0][punctuation )] [punctuation }]
      #|
    ),
  )
}

///|
test "review: short unicode escape does not swallow the closing quote" {
  inspect(
    show(
      (
        #|let s = "\u{1F"
        #|let t = """
        #|  \u{1F"""
        #|let u = 1
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration s] [operator =] [string "][escape \u{1F][string "]
      #|2|[keyword let] [variable+declaration t] [operator =] [string """]
      #|3|[string   ][escape \u{1F][string """]
      #|4|[keyword let] [variable+declaration u] [operator =] [number 1]
      #|
    ),
  )
}
