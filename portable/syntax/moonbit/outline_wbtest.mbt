// openseek's outline tests (`folding_host_wbtest.mbt`), on the scan alone:
// each text's folds as openseek's scanner gives them, in its terms (lines
// from 0: `body header first last`, `comments first last`). openseek's
// scanner has no string folds, so these leave them out; `strings` shows them.

///|
fn openseek(text : String) -> String {
  let lines = text.split("\n").collect()
  let out = []
  for fold in moonbit_source_folds(lines[:]) {
    match fold {
      Body(header~, from~, to~) => out.push("body \{header} \{from.0} \{to.0}")
      Comments(first~, last~) => out.push("comments \{first} \{last}")
      Strings(..) => ()
    }
  }
  out.sort()
  out.join("\n")
}

///|
/// The string folds of `text`: `first last` for each, lines from 0.
fn strings(text : String) -> String {
  let lines = text.split("\n").collect()
  let out = []
  for fold in moonbit_source_folds(lines[:]) {
    if fold is Strings(first~, last~) {
      out.push("\{first} \{last}")
    }
  }
  out.join("\n")
}

///|
test "MoonBit strings: a run of #| or $| lines folds after the line before it" {
  inspect(
    strings(
      (
        #|let prompt : String =
        #|  #|line 1
        #|  #|line 2
        #|
        #|let inline = #|first
        #|  #|second
        #|  #|third
        #|
        #|let one =
        #|  #|only
        #|
        #|let alone = #|alone
        #|
        #|fn f() -> String {
        #|  let name = "x"
        #|  let s =
        #|    $|hello \{name}
        #|    #|and more
        #|  s
        #|}
        #|///|
        #|let y = 1
      ),
    ),
    content=(
      #|0 2
      #|4 6
      #|8 9
      #|15 17
    ),
  )
}

///|
test "MoonBit strings: only a line that leads in heads a string" {
  // A finished line (`}`, `let x = 1`) is not the string's header, nor is
  // the end of a comment run; a lone comment and a trailing operator are.
  inspect(
    strings(
      (
        #|fn greet(name : String) -> String {
        #|  if name.is_empty() {
        #|    return "hi"
        #|  }
        #|  $|hello \{name}
        #|}
        #|let a =
        #|  // language = javascript
        #|  #|f()
        #|let b =
        #|  // one
        #|  // two
        #|  #|x
        #|  #|y
        #|let c = "a" +
        #|  #|b
        #|  #|c
        #|let d = foo(1) // note
        #|  #|e
        #|  #|f
      ),
    ),
    content=(
      #|7 8
      #|12 13
      #|14 16
      #|18 19
    ),
  )
}

///|
test "MoonBit strings: a run at the start or after a blank line keeps its own first line" {
  inspect(
    strings(
      (
        #|  #|a
        #|  #|b
        #|
        #|  #|c
        #|
        #|  #|d
        #|  #|e
        #|  #|f
      ),
    ),
    content=(
      #|0 1
      #|5 7
    ),
  )
}

///|
test "MoonBit outline keeps the complete signature and opening brace" {
  inspect(
    openseek(
      (
        #|fn f(
        #|  display_param : X,
        #|) -> ReturnType {
        #|  use(display_param)
        #|}
        #|tail
      ),
    ),
    content=(
      #|body 0 2 4
    ),
  )
}

///|
test "MoonBit outline scan ignores bodyless functions and literal braces" {
  inspect(
    openseek(
      (
        #|extern "js" fn foreign() -> Int = "() => ({ value: 1 })"
        #|let callback : (Int) -> Int =
        #|  fn(value) {
        #|    value + 1
        #|  }
        #|declare pub fn declared() -> Int
        #|fn[T] real(value : T) -> T {
        #|  let quoted = "\{"}"}"
        #|  let block = /* { */ value /* } */
        #|  let raw =
        #|    #| }
        #|  let interpolated =
        #|    $| }
        #|  block
        #|}
      ),
    ),
    content=(
      #|body 6 6 14
    ),
  )
}

///|
test "MoonBit comment-run scan finds only top-level plain runs" {
  inspect(
    openseek(
      (
        #|// header a
        #|// header b
        #|///|
        #|/// doc line one
        #|/// doc line two
        #|fn f() -> Int {
        #|  // inner a
        #|  // inner b
        #|  1
        #|}
        #|// solo
        #|
        #|// tail a
        #|// tail b
      ),
    ),
    content=(
      #|body 5 5 9
      #|comments 0 1
      #|comments 12 13
    ),
  )
}

///|
test "comments inside an in-progress declaration never form a run" {
  inspect(
    openseek(
      (
        #|fn f(
        #|  // keep a
        #|  // keep b
        #|) -> Int {
        #|  1
        #|}
        #|pub
        #|// prefix a
        #|// prefix b
        #|  fn g() -> Int {
        #|    2
        #|  }
      ),
    ),
    content=(
      #|body 0 3 5
      #|body 6 9 11
    ),
  )
}

///|
test "comments inside binding continuations never form a run" {
  inspect(
    openseek(
      (
        #|let xs : Array[Int] = [
        #|  // element a
        #|  // element b
        #|  1, 2,
        #|]
        #|let ys : Int = make(
        #|  // argument a
        #|  // argument b
        #|  3,
        #|)
        #|pub let header : String =
        #|  // continuation a
        #|  // continuation b
        #|  "line one\n" +
        #|  "line two\n"
        #|// trailing a
        #|// trailing b
      ),
    ),
    content=(
      #|comments 15 16
    ),
  )
}

///|
test "bodyless declarations and raw literals release comment runs" {
  inspect(
    openseek(
      (
        #|declare
        #|// pending a
        #|// pending b
        #|pub fn declared() -> Int
        #|let raw : String =
        #|  #| body one
        #|  #| body two
        #|// after raw a
        #|// after raw b
        #|declare fn lookup() -> Item?
        #|// optional a
        #|// optional b
      ),
    ),
    content=(
      #|comments 7 8
      #|comments 10 11
    ),
  )
}

///|
test "split bindings and declare signatures keep their comments" {
  inspect(
    openseek(
      (
        #|let x
        #|// binding a
        #|// binding b
        #|= 1
        #|declare pub fn
        #|// name a
        #|// name b
        #|lookup() -> Int
        #|// tail a
        #|// tail b
      ),
    ),
    content=(
      #|comments 8 9
    ),
  )
}

///|
test "aliases release runs while split constructs keep theirs" {
  inspect(
    openseek(
      (
        #|pub typealias Int as Id
        #|// alias a
        #|// alias b
        #|let value = /* explanation
        #|*/
        #|// note a
        #|// note b
        #|1 + 1
        #|declare fn lookup()
        #|// ret a
        #|// ret b
        #|-> Int
      ),
    ),
    content=(
      #|comments 1 2
    ),
  )
}

///|
test "keyword-led continuations swallow their comment runs" {
  inspect(
    openseek(
      (
        #|let v : Int = if c { 1 }
        #|// branch a
        #|// branch b
        #|else { 2 }
        #|let w : Unit = f
        #|// call a
        #|// call b
        #|(1)
        #|// tail a
        #|// tail b
      ),
    ),
    content=(
      #|comments 8 9
    ),
  )
}

///|
test "trivia gaps defer run decisions until the continuation" {
  inspect(
    openseek(
      (
        #|let v : Int = if c { 1 }
        #|// gap a
        #|// gap b
        #|
        #|else { 2 }
        #|// first a
        #|// first b
        #|
        #|noraise { 3 }
        #|// second a
        #|// second b
        #|/* spacer */
        #|is Some(_)
        #|// third a
        #|// third b
        #|
        #|// fourth a
        #|// fourth b
      ),
    ),
    content=(
      #|comments 13 14
      #|comments 16 17
    ),
  )
}

///|
test "queued gap runs and keyword tails stay with their construct" {
  inspect(
    openseek(
      (
        #|let v : Int = if c { 1 }
        #|// gap one a
        #|// gap one b
        #|
        #|// gap two a
        #|// gap two b
        #|else { 2 }
        #|let b : Bool = value is
        #|// tail a
        #|// tail b
        #|Some(_)
        #|// final a
        #|// final b
      ),
    ),
    content=(
      #|comments 11 12
    ),
  )
}

///|
test "prefixed continuations and split declarations keep comments" {
  inspect(
    openseek(
      (
        #|let v : Int = if c { 1 }
        #|// gap a
        #|// gap b
        #|/* rationale */ else { 2 }
        #|declare pub fn[T]
        #|// generic a
        #|// generic b
        #|lookup(value : T) -> T
        #|extern "js"
        #|// abi a
        #|// abi b
        #|fn foreign() -> Int = "() => 1"
        #|let d : Bool = !
        #|// not a
        #|// not b
        #|false
        #|// tail a
        #|// tail b
      ),
    ),
    content=(
      #|comments 16 17
    ),
  )
}

///|
test "same-start provider ranges yield to the comment run" {
  inspect(
    openseek(
      (
        #|// zero
        #|  // one
        #|  two
        #|tail
      ),
    ),
    content=(
      #|comments 0 1
    ),
  )
}

///|
test "provider ranges containing a comment run are retained" {
  inspect(
    openseek(
      (
        #|zero
        #|  // indent a
        #|  // indent b
        #|tail
      ),
    ),
    content=(
      #|comments 1 2
    ),
  )
}

///|
test "MoonBit outline collapses a copyright header to its first line" {
  inspect(
    openseek(
      (
        #|// Copyright 2026 Example Authors.
        #|// Licensed under Apache-2.0.
        #|// See LICENSE for details.
        #|
        #|fn f() -> Int {
        #|  1
        #|}
      ),
    ),
    content=(
      #|body 4 4 6
      #|comments 0 2
    ),
  )
}

///|
test "comment-only MoonBit file folds and survives option updates" {
  inspect(
    openseek(
      (
        #|// a
        #|// b
        #|// c
      ),
    ),
    content=(
      #|comments 0 2
    ),
  )
}

///|
test "formatted modifiers and impl headers remain visible" {
  inspect(
    openseek(
      (
        #|pub
        #|  fn first() -> Int {
        #|    1
        #|  }
        #|impl Eq for X with
        #|  fn equal(self, other) {
        #|    true
        #|  }
        #|tail
      ),
    ),
    content=(
      #|body 0 1 3
      #|body 4 5 7
    ),
  )
}

///|
test "repeated MoonBit outline fold is idempotent" {
  inspect(
    openseek(
      (
        #|fn f() -> Int {
        #|  1
        #|}
        #|tail
      ),
    ),
    content=(
      #|body 0 0 2
    ),
  )
}

///|
test "MoonBit outline survives folding decoration option updates" {
  inspect(
    openseek(
      (
        #|fn f() -> Int {
        #|  1
        #|}
        #|tail
      ),
    ),
    content=(
      #|body 0 0 2
    ),
  )
}

///|
test "MoonBit outline respects the configured folding limit" {
  inspect(
    openseek(
      (
        #|fn f() -> Int {
        #|  1
        #|}
        #|fn g() -> Int {
        #|  2
        #|}
        #|tail
      ),
    ),
    content=(
      #|body 0 0 2
      #|body 3 3 5
    ),
  )
}

///|
test "MoonBit outline preserves signatures with same-line bodies" {
  inspect(
    openseek(
      (
        #|fn f(
        #|  display_param : X,
        #|) -> ReturnType { display_param }
        #|tail
      ),
    ),
    content=(
      #|body 0 2 2
    ),
  )
}

///|
test "MoonBit outline folds brace-bodied types like function bodies" {
  inspect(
    openseek(
      (
        #|priv struct Content {
        #|  size : Int
        #|}
        #|#derive(Eq)
        #|pub(all) enum Color {
        #|  Red
        #|}
        #|struct Pair(Int, Int)
        #|pub(open) trait Render {
        #|  render(Self) -> String
        #|}
        #|suberror Oops
        #|fn after() -> Int {
        #|  1
        #|}
        #|suberror ParseError {
        #|  UnexpectedEnd
        #|}
      ),
    ),
    content=(
      #|body 0 0 2
      #|body 4 4 6
      #|body 8 8 10
      #|body 12 12 14
      #|body 15 15 17
    ),
  )
}

///|
test "folded MoonBit types render on one line like functions" {
  inspect(
    openseek(
      (
        #|priv struct Content {
        #|  size : Int
        #|  lines : Array[String]
        #|}
        #|#derive(Eq)
        #|pub(all) enum Color {
        #|  Red
        #|}
        #|tail
      ),
    ),
    content=(
      #|body 0 0 3
      #|body 5 5 7
    ),
  )
}

///|
test "keep supertraits and declarations sharing a closing line visible" {
  inspect(
    openseek(
      (
        #|pub trait Named:
        #|  Eq +
        #|  // The second supertrait.
        #|  Show {
        #|  name(Self) -> String
        #|}
        #|struct Pair {
        #|  value : Int
        #|}; let next = 1
      ),
    ),
    content=(
      #|body 0 3 5
      #|body 6 6 7
    ),
  )
}

///|
test "extenum declarations and extensions, including a file BOM" {
  inspect(
    openseek(
      (
        #|enum State {
        #|  Start
        #|}
        #|pub extenum Event
        #|extenum Event +=
        #|{
        #|  Tick
        #|}
      ),
    ),
    content=(
      #|body 0 0 2
      #|body 4 5 7
    ),
  )
}

///|
test "shared closing lines preserve signatures and leading operators" {
  inspect(
    openseek(
      (
        #|fn one(
        #|  x : Int,
        #|) -> Int { x }; let next = 2
        #|#schema.struct
        #|pub fn get() ->
        #|  Int {
        #|  1
        #|}
        #|pub extenum Event
        #|extenum Event
        #|  += {
        #|    Tick
        #|  }; #derive(Eq)
        #|struct Named {
        #|  name : String
        #|}
        #|trait Label
        #|  : Eq {
        #|  label(Self) -> String
        #|}
      ),
    ),
    content=(
      #|body 0 2 2
      #|body 4 5 7
      #|body 9 10 11
      #|body 13 13 15
      #|body 16 17 19
    ),
  )
}

///|
test "beyond openseek: a trait object's methods are declarations" {
  inspect(
    openseek(
      (
        #|fn &Logger::log(
        #|  self : &Logger,
        #|  // first
        #|  // second
        #|  s : String,
        #|) -> Unit {
        #|  self.write_string(s)
        #|}
      ),
    ),
    content="body 0 5 7",
  )
}
