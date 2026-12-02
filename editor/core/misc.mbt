// Miscellaneous helpers.

///|
pub let scroller_gap : Double = 50.0

///|
pub fn Delayed::new() -> Delayed {
  { id: 0, f: () => (), time: 0.0, }
}

///|
fn Delayed::on_timeout(self : Delayed) -> Unit {
  self.id = 0
  if self.time <= @js.now() {
    (self.f)()
  } else {
    self.id = @js.set_timeout(
      () => self.on_timeout(),
      (self.time - @js.now()).to_int(),
    )
  }
}

///|
pub fn Delayed::set(self : Delayed, ms : Int32, f : () -> Unit) -> Unit {
  self.f = f
  let time = @js.now() + ms.to_double()
  if self.id == 0 || time < self.time {
    @js.clear_timeout(self.id)
    self.id = @js.set_timeout(() => self.on_timeout(), ms)
    self.time = time
  }
}

///|
fn dmin(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn dabs(a : Double) -> Double {
  if a < 0.0 {
    -a
  } else {
    a
  }
}

///|
extern "js" fn math_round(d : Double) -> Double = "(d) => Math.round(d)"

///|
extern "js" fn math_ceil(d : Double) -> Double = "(d) => Math.ceil(d)"

///|
extern "js" fn math_floor(d : Double) -> Double = "(d) => Math.floor(d)"

///|
fn char_at(s : String, i : Int32) -> String {
  @js.str_char_at(s, i)
}

///|
fn slice(s : String, start : Int32, end? : Int32) -> String {
  match end {
    Some(e) => @js.str_slice(s, start, e)
    None => @js.str_slice(s, start, s.length())
  }
}

///|
fn index_of(s : String, sub : String, from~ : Int32 = 0) -> Int32 {
  @js.str_index_of(s, sub, from)
}

///|
fn code_at(s : String, i : Int32) -> Int32 {
  @js.str_code_at(s, i)
}

///|
pub fn is_word_char(ch : String, helper? : @js.RegExp) -> Bool {
  match helper {
    None => @commands.is_word_char_basic(ch)
    Some(h) =>
      if index_of(h.source(), "\\w") > -1 && @commands.is_word_char_basic(ch) {
        true
      } else {
        h.matches(ch)
      }
  }
}

///|
/// Returns the value in `[from, to]` closest to `from` that satisfies
/// `pred`. Assumes `to` satisfies `pred`.
pub fn find_first(pred : (Int32) -> Bool, from : Int32, to : Int32) -> Int32 {
  let dir = if from > to { -1 } else { 1 }
  let mut from = from
  let mut to = to
  while true {
    if from == to {
      return from
    }
    let mid_f = (from + to).to_double() / 2.0
    let mid = if dir < 0 {
      math_ceil(mid_f).to_int()
    } else {
      math_floor(mid_f).to_int()
    }
    if mid == from {
      return if pred(mid) { from } else { to }
    }
    if pred(mid) {
      to = mid
    } else {
      from = mid + dir
    }
  }
  from
}
