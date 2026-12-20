// openseek collapses a MoonBit file's top-level fold ranges when it opens
// the file (its `fold_top_level`). Once it takes its ranges from this
// engine, those are the depth-0 ranges here, so any change to them changes
// what every MoonBit file looks like on opening. They must stay what
// openseek's outline and indentation folds collapse: each declaration's
// body with its header visible, top-level comment runs, and each long
// top-level construct (a test, a table, a call) as one range.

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
    let kind = match r.kind {
      Declaration => "Declaration"
      LineComments => "LineComments"
      Brackets => "Brackets"
      _ => "other"
    }
    out.push("\{kind} \{key(r.from)}-\{key(r.to)} | \{lines[r.from.line]}")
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
