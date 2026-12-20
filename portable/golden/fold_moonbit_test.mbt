// MoonBit's outline folds (`@moonbit` outline.mbt) through the whole fold
// pass: bodies fold from their opening brace and keep their headers
// visible, and ranges that would hide part of a header are dropped.

///|
test "MoonBit: a body folds from its brace; the signature stays whole" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|fn f(
        #|  display_param : X,
        #|  // a note
        #|  // on the parameters
        #|) -> ReturnType {
        #|  use(display_param)
        #|}
        #|tail
      ),
    ),
    content="Declaration 4:17-6:0",
  )
}

///|
test "MoonBit: attributes, prefixes and impl headers stay above the fold" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|#derive(Show)
        #|pub(all) struct P {
        #|  x : Int
        #|}
        #|pub
        #|// prefix a
        #|// prefix b
        #|  fn g() -> Int {
        #|    [
        #|      2,
        #|    ][0]
        #|  }
        #|impl Show for P with fn output(
        #|  self,
        #|  logger,
        #|) {
        #|  logger.write_string("P")
        #|}
      ),
    ),
    content=(
      #|Declaration 1:19-3:0
      #|Declaration 7:17-11:2
      #|Brackets 8:5-10:4
      #|Declaration 15:3-17:0
    ),
  )
}

///|
test "MoonBit: a closing line shared with the next declaration stays visible" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|fn f() -> Int {
        #|  let x = 1
        #|  x
        #|}; let y = 2
        #|fn g() -> Int {
        #|  1
        #|} // trailing
      ),
    ),
    content=(
      #|Declaration 0:15-2:3
      #|Declaration 4:15-6:0
    ),
  )
}

///|
test "MoonBit: top-level comment runs, and runs nested in bodies" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|// Copyright
        #|// License
        #|///|
        #|/// docs
        #|/// more docs
        #|fn f() -> Int {
        #|  // inner a
        #|  // inner b
        #|  1
        #|}
      ),
    ),
    content=(
      #|LineComments 0:12-1:10
      #|Declaration 5:15-9:0
      #|LineComments 6:12-7:12
    ),
  )
}

///|
test "MoonBit: declarations in a Markdown fence fold in the document's offsets" {
  inspect(
    embedded_folds(
      "markdown",
      (
        #|- item
        #|  ```moonbit
        #|  fn f(
        #|    x : Int,
        #|  ) -> Int {
        #|    x
        #|  }
        #|  ```
      ),
    ),
    content="Declaration 4:12-6:2",
  )
}

///|
test "MoonBit: a one-line body keeps only its own line's start visible" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|fn a() -> Int { 0 }; let xs : Array[Int] = [
        #|  1,
        #|]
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
    content=(
      #|Brackets 0:44-2:0
      #|Declaration 8:11-10:0
    ),
  )
}
