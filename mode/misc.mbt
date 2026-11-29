// Column helpers shared by modes and the editor core.

///|
let leading_ws_re : @js.RegExp = @js.RegExp::new("[^\\s\\u00a0]")

///|
/// Counts the column offset in a string, taking tabs into account.
/// `end` defaults to the position of the first non-whitespace character.
pub fn count_column(
  string : String,
  end? : Int32,
  tab_size : Int32,
  start_index~ : Int32 = 0,
  start_value~ : Int32 = 0,
) -> Int32 {
  let end = match end {
    Some(e) => e
    None => {
      let e = leading_ws_re.search(string)
      if e == -1 {
        string.length()
      } else {
        e
      }
    }
  }
  for i = start_index, n = start_value {
    if i >= end {
      return n + (end - i)
    }
    let next_tab = @js.str_index_of(string, "\t", i)
    if next_tab < 0 || next_tab >= end {
      return n + (end - i)
    }
    let n1 = n + (next_tab - i)
    continue next_tab + 1, n1 + (tab_size - n1 % tab_size)
  }
}

///|
/// The inverse of `count_column`: find the offset that corresponds to a
/// particular column.
pub fn find_column(string : String, goal : Int32, tab_size : Int32) -> Int32 {
  for pos = 0, col = 0 {
    let mut next_tab = @js.str_index_of(string, "\t", pos)
    if next_tab == -1 {
      next_tab = string.length()
    }
    let skipped = next_tab - pos
    if next_tab == string.length() || col + skipped >= goal {
      return pos + @cmp.minimum(skipped, goal - col)
    }
    let col1 = col + (next_tab - pos)
    let col2 = col1 + (tab_size - col1 % tab_size)
    let pos1 = next_tab + 1
    if col2 >= goal {
      return pos1
    }
    continue pos1, col2
  }
}

///|
let space_strs : Array[String] = [""]

///|
/// A string of `n` spaces.
pub fn space_str(n : Int32) -> String {
  while space_strs.length() <= n {
    space_strs.push(space_strs[space_strs.length() - 1] + " ")
  }
  space_strs[n]
}
