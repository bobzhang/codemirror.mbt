///|
fn show(source : String) -> String {
  @syntax.render(source, @tcl.mode().tokenizer().tokenize(source)[:])
}

///|
test "commands, substitutions and procedures" {
  inspect(
    show(
      (
        #|# Greeting helpers
        #|package require Tcl 8.6
        #|namespace eval ::greet {
        #|  variable count 0
        #|}
        #|proc ::greet::hello {name {greeting "Hello"}} {
        #|  incr ::greet::count
        #|  set msg "$greeting, ${name}! \[[clock format [clock seconds]]\]\n"
        #|  if {$::greet::count > 0x10 && [string length $msg]<=80} {
        #|    puts stdout $msg ;# trailing comment
        #|  } elseif {$name eq "bob"} { return -code error "no" } else {
        #|    my_logger -level 2 $msg
        #|  }
        #|  set colors(red) {#ff0000}
        #|  return $colors(red)
        #|}
        #|foreach {k v} [dict get $cfg] { lappend out $k-$v }
        #|expr {$i+1 * -2.5e3}
      ),
    ),
    content=(
      #|1|[comment # Greeting helpers]
      #|2|[keyword package] require Tcl [number 8.6]
      #|3|[keyword namespace] eval ::greet [punctuation {]
      #|4|  [keyword variable] [variable count] [number 0]
      #|5|[punctuation }]
      #|6|[keyword proc] [function+declaration ::greet::hello] [punctuation {]name [punctuation {]greeting [string "Hello"][punctuation }}] [punctuation {]
      #|7|  [keyword incr] [variable ::greet::count]
      #|8|  [keyword set] [variable msg] [string "][variable $greeting][string , ][variable ${name}][string ! ][escape \[][punctuation [][keyword clock] format [punctuation [][keyword clock] seconds[punctuation ]]][escape \]\n][string "]
      #|9|  [keyword if] [punctuation {][variable $::greet::count] [operator >] [number 0x10] [operator &&] [punctuation [][keyword string] length [variable $msg][punctuation ]][operator <=][number 80][punctuation }] [punctuation {]
      #|10|    [keyword puts] stdout [variable $msg] [punctuation ;][comment # trailing comment]
      #|11|  [punctuation }] [keyword elseif] [punctuation {][variable $name] [operator eq] [string "bob"][punctuation }] [punctuation {] [keyword return] -code error [string "no"] [punctuation }] [keyword else] [punctuation {]
      #|12|    [function my_logger] -level [number 2] [variable $msg]
      #|13|  [punctuation }]
      #|14|  [keyword set] [variable colors][punctuation (]red[punctuation )] [punctuation {]#ff0000[punctuation }]
      #|15|  [keyword return] [variable $colors][punctuation (]red[punctuation )]
      #|16|[punctuation }]
      #|17|[keyword foreach] [punctuation {]k v[punctuation }] [punctuation [][keyword dict] get [variable $cfg][punctuation ]] [punctuation {] [keyword lappend] [variable out] [variable $k][operator -][variable $v] [punctuation }]
      #|18|[keyword expr] [punctuation {][variable $i][operator +][number 1] [operator *] [operator -][number 2.5e3][punctuation }]
      #|
    ),
  )
}

///|
test "strings, comments and commands span lines" {
  inspect(
    show(
      (
        #|set text "first line
        #|second $line [join $parts ,]
        #|end" ; puts $text
        #|# a comment \
        #|  continued
        #|exec ls -l \
        #|  # not a comment
        #|after 100
      ),
    ),
    content=(
      #|1|[keyword set] [variable text] [string "first line]
      #|2|[string second ][variable $line][string  ][punctuation [][keyword join] [variable $parts] ,[punctuation ]]
      #|3|[string end"] [punctuation ;] [keyword puts] [variable $text]
      #|4|[comment # a comment \]
      #|5|[comment   continued]
      #|6|[keyword exec] ls -l [escape \]
      #|7|  # not a comment
      #|8|[keyword after] [number 100]
      #|
    ),
  )
}
