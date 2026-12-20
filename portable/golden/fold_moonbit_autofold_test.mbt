// openseek collapses a MoonBit file's top-level fold ranges when it opens
// the file (its `fold_top_level`). Once it takes its ranges from this
// engine, those are the depth-0 ranges here, so any change to them changes
// what every MoonBit file looks like on opening. They must stay what
// openseek's outline and indentation folds collapse: each declaration's
// body with its header visible, top-level comment runs, each long
// top-level construct (a test, a table, a call) as one range, and each
// multi-line `#|` string with the line before it visible.

///|
fn kind_name(kind : @fold.Kind) -> String {
  match kind {
    Declaration => "Declaration"
    LineComments => "LineComments"
    Brackets => "Brackets"
    String => "String"
    _ => "other"
  }
}

///|
/// The ranges of MoonBit `text` that no other range holds, one per line,
/// with the first line of each.
fn top_level(text : String) -> String {
  let tokenizer = @languages.tokenizer("moonbit").unwrap()
  let lines = @syntax.lines(text)
  let out = []
  let mut end : @fold.Pos? = None
  for r in @fold.collect(tokenizer, text).ranges {
    if end is Some(e) && r.from < e {
      continue
    }
    end = Some(r.to)
    out.push(
      "\{kind_name(r.kind)} \{key(r.from)}-\{key(r.to)} | \{lines[r.from.line]}",
    )
  }
  out.join("\n")
}

///|
test "openseek's auto-fold: what a MoonBit file collapses to on opening" {
  // Kept visible: the copyright's first line, each header whole (a
  // signature's comments stay with it), and the first line of each long
  // top-level construct. Comments inside a body or a call fold within it.
  inspect(
    top_level(
      (
        #|// Copyright 2026
        #|// SPDX-License-Identifier: MIT
        #|
        #|///|
        #|/// A point.
        #|#derive(Show, Eq)
        #|pub(all) struct Point {
        #|  x : Int
        #|  y : Int
        #|}
        #|
        #|///|
        #|pub fn Point::scale(
        #|  self : Point,
        #|  // the factor
        #|  // applied to both
        #|  by : Int,
        #|) -> Point {
        #|  // inner a
        #|  // inner b
        #|  { x: self.x * by, y: self.y * by }
        #|}
        #|
        #|///|
        #|let policy : Policy = Policy(
        #|  // why
        #|  // these
        #|  names=[
        #|    "a",
        #|  ],
        #|)
        #|
        #|///|
        #|let table : Array[Int] = [
        #|  1,
        #|  2,
        #|]
        #|
        #|///|
        #|fn &Logger::log(
        #|  self : &Logger,
        #|  s : String,
        #|) -> Unit {
        #|  self.write_string(s)
        #|}
        #|
        #|///|
        #|extern "js" fn foreign(
        #|  x : Int,
        #|) -> Int = "(x) => x"
        #|
        #|///|
        #|test "scale" {
        #|  inspect(Point::{ x: 1, y: 2 }.scale(by=2))
        #|}
      ),
    ),
    content=(
      #|LineComments 0:17-1:31 | // Copyright 2026
      #|Declaration 6:23-9:0 | pub(all) struct Point {
      #|Declaration 17:12-21:0 | ) -> Point {
      #|Brackets 24:29-30:0 | let policy : Policy = Policy(
      #|Brackets 33:26-36:0 | let table : Array[Int] = [
      #|Declaration 42:11-44:0 | ) -> Unit {
      #|Brackets 47:23-49:0 | extern "js" fn foreign(
      #|Brackets 52:14-54:0 | test "scale" {
    ),
  )
}

///|
test "openseek's auto-fold: chained calls fold apart in whole lines" {
  // openseek folds whole lines: `}).filter(i => {` must stay visible, or
  // the second call's fold would be lost under the first.
  let text =
    #|let opts : Array[Int] = Array::makei(3, i => {
    #|  let j = i + 1
    #|  j
    #|}).filter(i => {
    #|  let k = i > 1
    #|  k
    #|})
  let lines = @syntax.lines(text)
  let tokenizer = @languages.tokenizer("moonbit").unwrap()
  inspect(
    @fold.collect(tokenizer, text)
    .lines(n => lines[n])
    .map(r => "\{r.start}-\{r.end} | \{lines[r.start]}")
    .join("\n"),
    content=(
      #|0-2 | let opts : Array[Int] = Array::makei(3, i => {
      #|3-5 | }).filter(i => {
    ),
  )
}

///|
/// `text`'s folds in whole lines, as openseek shows them: the kind, the
/// lines hidden after the visible one, and that line.
fn line_folds(text : String) -> String {
  let lines = @syntax.lines(text)
  let tokenizer = @languages.tokenizer("moonbit").unwrap()
  @fold.collect(tokenizer, text)
  .lines(n => lines[n])
  .map(r => "\{kind_name(r.kind)} \{r.start}-\{r.end} | \{lines[r.start]}")
  .join("\n")
}

///|
test "openseek's auto-fold: a #| string collapses under the line before it" {
  // The header line stays visible and the whole block folds, its last line
  // included; the doc comment after a block stays out of it.
  let text =
    #|///|
    #|let prompt : String =
    #|  #|line 1
    #|  #|line 2
    #|
    #|///|
    #|let inline : String = #|first
    #|  #|second
    #|  #|third
    #|///|
    #|let one : String =
    #|  #|only
    #|
    #|///|
    #|let alone : String = #|alone
    #|
    #|///|
    #|extern "js" fn now() -> Double =
    #|  #|() => {
    #|  #|  return Date.now()
    #|  #|}
    #|
    #|///|
    #|fn greet(name : String) -> String {
    #|  let s =
    #|    $|hello \{name}
    #|    #|and more
    #|  s
    #|}
  inspect(
    top_level(text),
    content=(
      #|String 1:21-3:10 | let prompt : String =
      #|String 6:29-8:9 | let inline : String = #|first
      #|String 10:18-11:8 | let one : String =
      #|String 17:32-20:5 | extern "js" fn now() -> Double =
      #|Declaration 23:35-28:0 | fn greet(name : String) -> String {
    ),
  )
  inspect(
    line_folds(text),
    content=(
      #|String 1-3 | let prompt : String =
      #|String 6-8 | let inline : String = #|first
      #|String 10-11 | let one : String =
      #|String 17-20 | extern "js" fn now() -> Double =
      #|Declaration 23-27 | fn greet(name : String) -> String {
      #|String 24-26 |   let s =
    ),
  )
}

///|
test "openseek's auto-fold: brackets of JavaScript in a #| string nest inside it" {
  let text =
    #|///|
    #|// language = javascript
    #|let script : String =
    #|  #|function f(a) {
    #|  #|  return [
    #|  #|    a,
    #|  #|  ]
    #|  #|}
    #|
    #|///|
    #|let call : Unit = run(
    #|  #|a
    #|  #|b
    #|)
    #|
    #|///|
    #|extern "js" fn listen(
    #|  target : Int,
    #|  name : String,
    #|) -> Unit =
    #|  #|(target, name) =>
    #|  #|  target.on(name)
  inspect(
    top_level(text),
    content=(
      #|String 2:21-7:5 | let script : String =
      #|Brackets 10:22-13:0 | let call : Unit = run(
      #|Brackets 16:22-19:0 | extern "js" fn listen(
      #|String 19:11-21:21 | ) -> Unit =
    ),
  )
  inspect(
    line_folds(text),
    content=(
      #|String 2-7 | let script : String =
      #|Brackets 3-7 |   #|function f(a) {
      #|Brackets 4-6 |   #|  return [
      #|Brackets 10-12 | let call : Unit = run(
      #|Brackets 16-18 | extern "js" fn listen(
      #|String 19-21 | ) -> Unit =
    ),
  )
}

///|
test "openseek's auto-fold: strings stay open in a header, and fold apart from comments" {
  // A default argument is part of the signature, which stays visible. A
  // comment run before a block keeps the block's first line visible, so
  // both fold.
  let text =
    #|///|
    #|fn greet(
    #|  message~ : String = (
    #|    #|Hello
    #|    #|World
    #|  ),
    #|) -> String {
    #|  message
    #|}
    #|
    #|///|
    #|let prompt : String =
    #|  // Keep these lines
    #|  // in this order.
    #|  #|first
    #|  #|second
  inspect(
    line_folds(text),
    content=(
      #|Declaration 6-7 | ) -> String {
      #|LineComments 12-13 |   // Keep these lines
      #|String 14-15 |   #|first
    ),
  )
}

///|
test "openseek's auto-fold: embedded ranges end with the string over blank lines" {
  let text =
    #|// language = markdown
    #|let doc : String =
    #|  #|# Title
    #|  #|Body
    #|
    #|let n : Int = 1
    #|
  inspect(
    line_folds(text),
    content=(
      #|String 1-3 | let doc : String =
      #|other 2-3 |   #|# Title
    ),
  )
}

///|
test "openseek's auto-fold: a string wins over an embedded range of the same span" {
  let text =
    #|// language = markdown
    #|let doc : String = #|# Title
    #|  #|body
    #|
    #|let n : Int = 1
  inspect(
    top_level(text),
    content=(
      #|String 1:28-2:8 | let doc : String = #|# Title
    ),
  )
}
