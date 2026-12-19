///|
fn show(dialect : @mllike.Dialect, source : String) -> String {
  let tokenizer = @mllike.mode(dialect~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "ocaml" {
  inspect(
    show(
      OCaml,
      (
        #|(* comment (* nested *) *)
        #|(** The factorial. *)
        #|let rec fact n = if n = 0 then 1 else n * fact (n - 1)
        #|type 'a t = { x : int; mutable y : float } and u = A | B of 'a
        #|let s = "str\"ing\n" and q = {id|long
        #|string|id}
        #|match x with `Tag -> f ~label ?opt 0x1F 0b101 1.5e3 'c' | _ -> raise Not_found
        #|let () = List.iter (( * ) 2) [1; 2] (*) not a comment
      ),
    ),
    content=(
      #|1|[comment (* comment (* nested *) *)]
      #|2|[comment+doc (** The factorial. *)]
      #|3|[keyword let] [keyword rec] [function+declaration fact] [variable n] [operator =] [keyword if] [variable n] [operator =] [number 0] [keyword then] [number 1] [keyword else] [variable n] [operator *] [variable fact] [punctuation (][variable n] [operator -] [number 1][punctuation )]
      #|4|[keyword type] [type 'a] [type+declaration t] [operator =] [punctuation {] [variable x] [punctuation :] [type+builtin int][punctuation ;] [keyword mutable] [variable y] [punctuation :] [type+builtin float] [punctuation }] [keyword and] [type+declaration u] [operator =] [type A] [operator |] [type B] [keyword of] [type 'a]
      #|5|[keyword let] [variable+declaration s] [operator =] [string "str][escape \"][string ing][escape \n][string "] [keyword and] [variable+declaration q] [operator =] [string {id|long]
      #|6|[string string|id}]
      #|7|[keyword match] [variable x] [keyword with] [type `Tag] [operator ->] [variable f] [attribute ~label] [attribute ?opt] [number 0x1F] [number 0b101] [number 1.5e3] [string 'c'] [operator |] [variable _] [operator ->] [function+builtin raise] [type Not_found]
      #|8|[keyword let] [punctuation ()] [operator =] [meta List.][variable iter] [punctuation ((] [operator *] [punctuation )] [number 2][punctuation )] [punctuation [][number 1][punctuation ;] [number 2][punctuation ]] [punctuation (][operator *][punctuation )] [function+builtin not] [variable a] [variable comment]
      #|
    ),
  )
}

///|
test "fsharp" {
  inspect(
    show(
      FSharp,
      (
        #|// comment
        #|/// Docs.
        #|let x = 42 // trailing
        #|type Shape() =
        #|  member this.F() = async { return! g() }
        #|List.map (fun x -> x + 1) [1..10]
        #|let s = @"C:\path ""quoted""" + """triple
        #|"quoted" lines"""
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[comment+doc /// Docs.]
      #|3|[keyword let] [variable+declaration x] [operator =] [number 42] [comment // trailing]
      #|4|[keyword type] [type+declaration Shape][punctuation ()] [operator =]
      #|5|  [keyword member] [variable this][punctuation .][function+declaration F][punctuation ()] [operator =] [variable async] [punctuation {] [keyword return!] [variable g][punctuation ()] [punctuation }]
      #|6|[meta List.][variable map] [punctuation (][keyword fun] [variable x] [operator ->] [variable x] [operator +] [number 1][punctuation )] [punctuation [][number 1][operator ..][number 10][punctuation ]]
      #|7|[keyword let] [variable+declaration s] [operator =] [string @"C:\path ][escape ""][string quoted][escape ""][string "] [operator +] [string """triple]
      #|8|[string "quoted" lines"""]
      #|
    ),
  )
}

///|
test "sml" {
  inspect(
    show(
      SML,
      (
        #|(* comment *)
        #|fun fact 0 = 1
        #|  | fact n = n * fact (n - 1)
        #|datatype 'a tree = Leaf | Node of 'a tree * 'a * 'a tree
        #|val c = #"a" andalso true
      ),
    ),
    content=(
      #|1|[comment (* comment *)]
      #|2|[keyword fun] [function+declaration fact] [number 0] [operator =] [number 1]
      #|3|  [operator |] [variable fact] [variable n] [operator =] [variable n] [operator *] [variable fact] [punctuation (][variable n] [operator -] [number 1][punctuation )]
      #|4|[keyword datatype] [type 'a] [type+declaration tree] [operator =] [type Leaf] [operator |] [type Node] [keyword of] [type 'a] [variable tree] [operator *] [type 'a] [operator *] [type 'a] [variable tree]
      #|5|[keyword val] [variable+declaration c] [operator =] [string #"a"] [keyword andalso] [keyword true]
      #|
    ),
  )
}

///|
test "a doc comment may open at the end of a line" {
  let shown = show(OCaml, "(**\n  Docs.\n*)\n(***)\n(**)")
  assert_true(shown.contains("1|[comment+doc (**]"))
  assert_true(shown.contains("3|[comment+doc *)]"))
  assert_true(shown.contains("4|[comment (***)]"))
  assert_true(shown.contains("5|[comment (**)]"))
}
