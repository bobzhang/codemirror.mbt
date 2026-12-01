// Expected values come from upstream CodeMirror 5's src/util/bidi.js
// (getOrder, getBidiPartAt and the live bidiOther binding) run in Node on
// the same inputs. -1 stands for upstream's null.

///|
fn order_json(order : @model.BidiOrder) -> String {
  match order {
    NotComputed => "NotComputed"
    Ltr => "Ltr"
    Parts(parts) =>
      "[" + parts.map(p => "[\{p.level},\{p.from},\{p.to}]").join(",") + "]"
  }
}

///|
test "bidi ordering matches upstream" {
  let cases = [
    ("hello world", "ltr"),
    ("", "ltr"),
    ("שלום", "ltr"),
    ("abc שלום def", "ltr"),
    ("  שלום עולם  ", "ltr"),
    ("مرحبا 123 بالعالم", "ltr"),
    ("مرحبا ١٢٣ x", "ltr"),
    ("a 1,5% ב", "ltr"),
    ("hello world", "rtl"),
    ("abc שלום def", "rtl"),
    ("x\u{200b}שלום\u{200c}y", "ltr"),
    ("ابت\u{64b}ث 12+3", "ltr"),
  ]
  let out = cases.map(c => {
    let (text, dir) = c
    "\{dir} " + order_json(@model.bidi_ordering(text, dir))
  })
  inspect(
    out.join("\n"),
    content=(
      #|ltr Ltr
      #|ltr Ltr
      #|ltr [[1,0,4]]
      #|ltr [[0,0,4],[1,4,8],[0,8,12]]
      #|ltr [[0,0,2],[1,2,11],[0,11,13]]
      #|ltr [[1,9,17],[2,6,9],[1,0,6]]
      #|ltr [[2,6,9],[1,0,6],[0,9,11]]
      #|ltr [[0,0,7],[1,7,8]]
      #|rtl [[0,0,11]]
      #|rtl [[0,9,12],[1,3,9],[0,0,3]]
      #|ltr [[0,0,2],[1,2,7],[0,7,8]]
      #|ltr [[2,9,10],[1,8,9],[2,6,8],[1,0,6]]
    ),
  )
}

///|
test "bidi part lookup matches upstream" {
  guard @model.bidi_ordering("abc שלום def", "ltr") is Parts(parts) else {
    fail("expected parts")
  }
  let cases : Array[(Int32, @selection.Sticky?)] = [
    (0, None),
    (3, None),
    (3, Some(Before)),
    (4, Some(After)),
    (8, Some(Before)),
    (8, Some(After)),
    (12, None),
  ]
  let out = cases.map(c => {
    let part = @model.get_bidi_part_at(parts, c.0, c.1)
    "\{c.0} \{part.unwrap_or(-1)} \{@model.bidi_other.val.unwrap_or(-1)}"
  })
  inspect(
    out.join("\n"),
    content=(
      #|0 0 -1
      #|3 0 -1
      #|3 0 -1
      #|4 1 0
      #|8 1 2
      #|8 2 1
      #|12 2 2
    ),
  )
}

///|
test "iterating sections reports directions and part indices" {
  let out = []
  @model.iterate_bidi_sections(
    @model.bidi_ordering("abc שלום def", "ltr"),
    2,
    10,
    (from, to, dir, i) => out.push("\{from}-\{to} \{dir} \{i}"),
  )
  @model.iterate_bidi_sections(Ltr, 1, 3, (from, to, dir, i) => {
    out.push("\{from}-\{to} \{dir} \{i}")
  })
  inspect(out.join(", "), content="2-4 ltr 0, 4-8 rtl 1, 8-10 ltr 2, 1-3 ltr 0")
}
