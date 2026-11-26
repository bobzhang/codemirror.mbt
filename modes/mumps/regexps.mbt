// GENERATED from mode/mumps/mumps.js. Do not edit.

///|
let single_operators : @js.RegExp = @js.RegExp::new(
  "^[\\+\\-\\*/&#!_?\\\\<>=\\'\\[\\]]",
)

///|
let double_operators : @js.RegExp = @js.RegExp::new(
  "^(('=)|(<=)|(>=)|('>)|('<)|([[)|(]])|(^$))",
)

///|
let single_delimiters : @js.RegExp = @js.RegExp::new("^[\\.,:]")

///|
let brackets : @js.RegExp = @js.RegExp::new("[()]")

///|
let identifiers : @js.RegExp = @js.RegExp::new("^[%A-Za-z][A-Za-z0-9]*")

///|
let intrinsic_funcs : @js.RegExp = @js.RegExp::new(
  "^((\\$ascii)|(\\$char)|(\\$data)|(\\$ecode)|(\\$estack)|(\\$etrap)|(\\$extract)|(\\$find)|(\\$fnumber)|(\\$get)|(\\$horolog)|(\\$io)|(\\$increment)|(\\$job)|(\\$justify)|(\\$length)|(\\$name)|(\\$next)|(\\$order)|(\\$piece)|(\\$qlength)|(\\$qsubscript)|(\\$query)|(\\$quit)|(\\$random)|(\\$reverse)|(\\$select)|(\\$stack)|(\\$test)|(\\$text)|(\\$translate)|(\\$view)|(\\$x)|(\\$y)|(\\$a)|(\\$c)|(\\$d)|(\\$e)|(\\$ec)|(\\$es)|(\\$et)|(\\$f)|(\\$fn)|(\\$g)|(\\$h)|(\\$i)|(\\$j)|(\\$l)|(\\$n)|(\\$na)|(\\$o)|(\\$p)|(\\$q)|(\\$ql)|(\\$qs)|(\\$r)|(\\$re)|(\\$s)|(\\$st)|(\\$t)|(\\$tr)|(\\$v)|(\\$z))\\b",
  flags="i",
)

///|
let command : @js.RegExp = @js.RegExp::new(
  "^((break)|(close)|(do)|(else)|(for)|(goto)|(halt)|(hang)|(if)|(job)|(kill)|(lock)|(merge)|(new)|(open)|(quit)|(read)|(set)|(tcommit)|(trollback)|(tstart)|(use)|(view)|(write)|(xecute)|(b)|(c)|(d)|(e)|(f)|(g)|(h)|(i)|(j)|(k)|(l)|(m)|(n)|(o)|(q)|(r)|(s)|(tc)|(tro)|(ts)|(u)|(v)|(w)|(x))\\b",
  flags="i",
)
