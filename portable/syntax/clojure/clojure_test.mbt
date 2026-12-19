///|
fn show(source : String) -> String {
  @syntax.render(source, @clojure.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|; Clojure sample
        #|(ns demo.core
        #|  (:require [clojure.string :as str]))
        #|(defn greet
        #|  "Docstring \"here\"
        #|  continued"
        #|  [name & {:keys [loud?] :or {loud? false}}]
        #|  (let [msg (str "Hello, " name "!")]
        #|    (if loud? (str/upper-case msg) (String/valueOf msg))))
        #|(def nums [1 2.5 -3/4 0x1F 1e3 \a \newline 36rZZ 1N])
        #|(defmacro unless [test & body] `(if (not ~test) (do ~@body)))
        #|#{:a ::b} #"regex\d+" #_(ignored
        #|  form) 'kept
        #|(->> nums (map inc) (filter odd?) (reduce +))
        #|@atom-ref 'quoted nil true #(+ % 1)
      ),
    ),
    content=(
      #|1|[comment ; Clojure sample]
      #|2|[punctuation (][keyword ns] [variable demo.core]
      #|3|  [punctuation (][variable+readonly :require] [punctuation [][variable clojure.string] [variable+readonly :as] [variable+builtin str][punctuation ]))]
      #|4|[punctuation (][keyword defn] [function+declaration greet]
      #|5|  [string "Docstring ][escape \"][string here][escape \"]
      #|6|[string   continued"]
      #|7|  [punctuation [][variable+declaration name] [keyword &] [punctuation {][variable+readonly :keys] [punctuation [][variable+declaration loud?][punctuation ]] [variable+readonly :or] [punctuation {][variable+declaration loud?] [keyword false][punctuation }}]]
      #|8|  [punctuation (][keyword let] [punctuation [][variable msg] [punctuation (][function+builtin str] [string "Hello, "] [variable+builtin name] [string "!"][punctuation )]]
      #|9|    [punctuation (][keyword if] [variable loud?] [punctuation (][meta str/][function upper-case] [variable msg][punctuation )] [punctuation (][meta String/][function valueOf] [variable msg][punctuation ))))]
      #|10|[punctuation (][keyword def] [variable+declaration nums] [punctuation [][number 1] [number 2.5] [number -3/4] [number 0x1F] [number 1e3] [string \a] [string \newline] [number 36rZZ] [number 1N][punctuation ])]
      #|11|[punctuation (][keyword defmacro] [function+declaration unless] [punctuation [][variable+declaration test] [keyword &] [variable+declaration body][punctuation ]] [meta `][punctuation (][keyword if] [punctuation (][function+builtin not] [meta ~][variable+builtin test][punctuation )] [punctuation (][keyword do] [meta ~@][variable body][punctuation )))]
      #|12|[meta #][punctuation {][variable+readonly :a] [variable+readonly ::b][punctuation }] [regexp #"regex\d+"] [comment #_(ignored]
      #|13|[comment   form)] [meta '][variable kept]
      #|14|[punctuation (][keyword ->>] [variable nums] [punctuation (][function+builtin map] [variable+builtin inc][punctuation )] [punctuation (][function+builtin filter] [variable+builtin odd?][punctuation )] [punctuation (][function+builtin reduce] [variable+builtin +][punctuation ))]
      #|15|[meta @][variable atom-ref] [meta '][variable quoted] [keyword nil] [keyword true] [meta #][punctuation (][function+builtin +] [variable %] [number 1][punctuation )]
      #|
    ),
  )
}

///|
/// Whether `source` renders with `expected` on its line `line` (from 1).
fn renders(source : String, line : Int32, expected : String) -> Bool {
  show(source).split("\n").nth(line - 1).unwrap().contains(expected)
}

///|
test "strings inside discarded forms span lines" {
  assert_true(
    renders("#_\"hello\nworld\" x", 2, "[comment world\"] [variable x]"),
  )
  assert_true(
    renders(
      "#_(foo \"hello\nworld\") (inc x)", 2, "[comment world\")] [punctuation (]",
    ),
  )
  assert_true(renders("#_#\"re\" x", 1, "[comment #_#\"re\"] [variable x]"))
  // A symbol and the list after it are two forms.
  assert_true(renders("#_foo(bar)", 1, "[comment #_foo][punctuation (]"))
}

///|
test "discarded characters" {
  assert_true(renders("#_\\( x", 1, "[comment #_\\(] [variable x]"))
  assert_true(renders("(f #_\\a)", 1, "[comment #_\\a][punctuation )]"))
  assert_true(renders("(f #_(g \\)) x)", 1, "[comment #_(g \\))] [variable x]"))
}
