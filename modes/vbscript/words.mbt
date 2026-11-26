// GENERATED from mode/vbscript/vbscript.js. Do not edit.

///|
let keywords : @js.RegExp = @js.RegExp::new(
  "^((dim)|(redim)|(then)|(until)|(randomize)|(byval)|(byref)|(new)|(property)|(exit)|(in)|(const)|(private)|(public)|(get)|(set)|(let)|(stop)|(on error resume next)|(on error goto 0)|(option explicit)|(call)|(me))\\b",
  flags="i",
)

///|
let atoms : @js.RegExp = @js.RegExp::new(
  "^((true)|(false)|(nothing)|(empty)|(null))\\b",
  flags="i",
)

///|
let builtin_funcs : @js.RegExp = @js.RegExp::new(
  "^((abs)|(array)|(asc)|(atn)|(cbool)|(cbyte)|(ccur)|(cdate)|(cdbl)|(chr)|(cint)|(clng)|(cos)|(csng)|(cstr)|(date)|(dateadd)|(datediff)|(datepart)|(dateserial)|(datevalue)|(day)|(escape)|(eval)|(execute)|(exp)|(filter)|(formatcurrency)|(formatdatetime)|(formatnumber)|(formatpercent)|(getlocale)|(getobject)|(getref)|(hex)|(hour)|(inputbox)|(instr)|(instrrev)|(int)|(fix)|(isarray)|(isdate)|(isempty)|(isnull)|(isnumeric)|(isobject)|(join)|(lbound)|(lcase)|(left)|(len)|(loadpicture)|(log)|(ltrim)|(rtrim)|(trim)|(maths)|(mid)|(minute)|(month)|(monthname)|(msgbox)|(now)|(oct)|(replace)|(rgb)|(right)|(rnd)|(round)|(scriptengine)|(scriptenginebuildversion)|(scriptenginemajorversion)|(scriptengineminorversion)|(second)|(setlocale)|(sgn)|(sin)|(space)|(split)|(sqr)|(strcomp)|(string)|(strreverse)|(tan)|(time)|(timer)|(timeserial)|(timevalue)|(typename)|(ubound)|(ucase)|(unescape)|(vartype)|(weekday)|(weekdayname)|(year))\\b",
  flags="i",
)

///|
let word_operators : @js.RegExp = @js.RegExp::new(
  "^((and)|(or)|(not)|(xor)|(is)|(mod)|(eqv)|(imp))\\b",
  flags="i",
)

///|
let opening : @js.RegExp = @js.RegExp::new(
  "^((class)|(sub)|(select)|(while)|(if)|(function)|(property)|(with)|(for))\\b",
  flags="i",
)

///|
let middle : @js.RegExp = @js.RegExp::new(
  "^((else)|(elseif)|(case))\\b",
  flags="i",
)

///|
let closing : @js.RegExp = @js.RegExp::new(
  "^((next)|(loop)|(wend))\\b",
  flags="i",
)

///|
let double_closing : @js.RegExp = @js.RegExp::new("^((end))\\b", flags="i")

///|
let do_opening : @js.RegExp = @js.RegExp::new("^((do))\\b", flags="i")

///|
let no_indent_words : @js.RegExp = @js.RegExp::new(
  "^((on error resume next)|(exit))\\b",
  flags="i",
)

///|
let comment : @js.RegExp = @js.RegExp::new("^((rem))\\b", flags="i")

///|
let plain_builtin_objs : @js.RegExp = @js.RegExp::new(
  "^((WScript)|(err)|(debug)|(RegExp)|(vbBlack)|(vbRed)|(vbGreen)|(vbYellow)|(vbBlue)|(vbMagenta)|(vbCyan)|(vbWhite)|(vbBinaryCompare)|(vbTextCompare)|(vbSunday)|(vbMonday)|(vbTuesday)|(vbWednesday)|(vbThursday)|(vbFriday)|(vbSaturday)|(vbUseSystemDayOfWeek)|(vbFirstJan1)|(vbFirstFourDays)|(vbFirstFullWeek)|(vbGeneralDate)|(vbLongDate)|(vbShortDate)|(vbLongTime)|(vbShortTime)|(vbObjectError)|(vbOKOnly)|(vbOKCancel)|(vbAbortRetryIgnore)|(vbYesNoCancel)|(vbYesNo)|(vbRetryCancel)|(vbCritical)|(vbQuestion)|(vbExclamation)|(vbInformation)|(vbDefaultButton1)|(vbDefaultButton2)|(vbDefaultButton3)|(vbDefaultButton4)|(vbApplicationModal)|(vbSystemModal)|(vbOK)|(vbCancel)|(vbAbort)|(vbRetry)|(vbIgnore)|(vbYes)|(vbNo)|(vbCr)|(VbCrLf)|(vbFormFeed)|(vbLf)|(vbNewLine)|(vbNullChar)|(vbNullString)|(vbTab)|(vbVerticalTab)|(vbUseDefault)|(vbTrue)|(vbFalse)|(vbEmpty)|(vbNull)|(vbInteger)|(vbLong)|(vbSingle)|(vbDouble)|(vbCurrency)|(vbDate)|(vbString)|(vbObject)|(vbError)|(vbBoolean)|(vbVariant)|(vbDataObject)|(vbDecimal)|(vbByte)|(vbArray))\\b",
  flags="i",
)

///|
let plain_known : @js.RegExp = @js.RegExp::new(
  "^((clear)|(execute)|(raise)|(replace)|(test)|(write)|(writeline)|(close)|(open)|(state)|(eof)|(update)|(addnew)|(end)|(createobject)|(quit)|(description)|(firstindex)|(global)|(helpcontext)|(helpfile)|(ignorecase)|(length)|(number)|(pattern)|(source)|(value)|(count))\\b",
  flags="i",
)

///|
let plain_known_words : Array[String] = [
  "clear", "execute", "raise", "replace", "test", "write", "writeline", "close",
  "open", "state", "eof", "update", "addnew", "end", "createobject", "quit", "description",
  "firstindex", "global", "helpcontext", "helpfile", "ignorecase", "length", "number",
  "pattern", "source", "value", "count",
]

///|
let asp_builtin_objs : @js.RegExp = @js.RegExp::new(
  "^((WScript)|(err)|(debug)|(RegExp)|(vbBlack)|(vbRed)|(vbGreen)|(vbYellow)|(vbBlue)|(vbMagenta)|(vbCyan)|(vbWhite)|(vbBinaryCompare)|(vbTextCompare)|(vbSunday)|(vbMonday)|(vbTuesday)|(vbWednesday)|(vbThursday)|(vbFriday)|(vbSaturday)|(vbUseSystemDayOfWeek)|(vbFirstJan1)|(vbFirstFourDays)|(vbFirstFullWeek)|(vbGeneralDate)|(vbLongDate)|(vbShortDate)|(vbLongTime)|(vbShortTime)|(vbObjectError)|(vbOKOnly)|(vbOKCancel)|(vbAbortRetryIgnore)|(vbYesNoCancel)|(vbYesNo)|(vbRetryCancel)|(vbCritical)|(vbQuestion)|(vbExclamation)|(vbInformation)|(vbDefaultButton1)|(vbDefaultButton2)|(vbDefaultButton3)|(vbDefaultButton4)|(vbApplicationModal)|(vbSystemModal)|(vbOK)|(vbCancel)|(vbAbort)|(vbRetry)|(vbIgnore)|(vbYes)|(vbNo)|(vbCr)|(VbCrLf)|(vbFormFeed)|(vbLf)|(vbNewLine)|(vbNullChar)|(vbNullString)|(vbTab)|(vbVerticalTab)|(vbUseDefault)|(vbTrue)|(vbFalse)|(vbEmpty)|(vbNull)|(vbInteger)|(vbLong)|(vbSingle)|(vbDouble)|(vbCurrency)|(vbDate)|(vbString)|(vbObject)|(vbError)|(vbBoolean)|(vbVariant)|(vbDataObject)|(vbDecimal)|(vbByte)|(vbArray)|(server)|(response)|(request)|(session)|(application))\\b",
  flags="i",
)

///|
let asp_known : @js.RegExp = @js.RegExp::new(
  "^((clear)|(execute)|(raise)|(replace)|(test)|(write)|(writeline)|(close)|(open)|(state)|(eof)|(update)|(addnew)|(end)|(createobject)|(quit)|(description)|(firstindex)|(global)|(helpcontext)|(helpfile)|(ignorecase)|(length)|(number)|(pattern)|(source)|(value)|(count)|(addheader)|(appendtolog)|(binarywrite)|(end)|(flush)|(redirect)|(binaryread)|(remove)|(removeall)|(lock)|(unlock)|(abandon)|(getlasterror)|(htmlencode)|(mappath)|(transfer)|(urlencode)|(buffer)|(cachecontrol)|(charset)|(contenttype)|(expires)|(expiresabsolute)|(isclientconnected)|(pics)|(status)|(clientcertificate)|(cookies)|(form)|(querystring)|(servervariables)|(totalbytes)|(contents)|(staticobjects)|(codepage)|(lcid)|(sessionid)|(timeout)|(scripttimeout))\\b",
  flags="i",
)

///|
let asp_known_words : Array[String] = [
  "clear", "execute", "raise", "replace", "test", "write", "writeline", "close",
  "open", "state", "eof", "update", "addnew", "end", "createobject", "quit", "description",
  "firstindex", "global", "helpcontext", "helpfile", "ignorecase", "length", "number",
  "pattern", "source", "value", "count", "addheader", "appendtolog", "binarywrite",
  "end", "flush", "redirect", "binaryread", "remove", "removeall", "lock", "unlock",
  "abandon", "getlasterror", "htmlencode", "mappath", "transfer", "urlencode", "buffer",
  "cachecontrol", "charset", "contenttype", "expires", "expiresabsolute", "isclientconnected",
  "pics", "status", "clientcertificate", "cookies", "form", "querystring", "servervariables",
  "totalbytes", "contents", "staticobjects", "codepage", "lcid", "sessionid", "timeout",
  "scripttimeout",
]
