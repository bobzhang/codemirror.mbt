///|
/// `text` re-indented, checking that re-indenting again changes nothing.
fn reindent(text : String) -> String raise {
  let tokenizer = @rust.mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=4, tab_size=4)
  let once = tokenizer.reindent(text, config)
  assert_eq(tokenizer.reindent(once, config), once)
  once
}

///|
/// Flush every line left.
fn flatten(text : String) -> String {
  let out = []
  for line in @syntax.lines(text) {
    out.push(@syntax.Target::new(line).after.to_owned())
  }
  out.join("\n")
}

///|
test "everyday Rust, as rustfmt lays it out" {
  let rust =
    #|use std::collections::HashMap;
    #|use std::fmt::{self, Display};
    #|
    #|#[derive(Debug, Clone, PartialEq)]
    #|pub enum Shape {
    #|    Circle { radius: f64 },
    #|    Rect(f64, f64),
    #|    Empty,
    #|}
    #|
    #|#[cfg_attr(
    #|    feature = "serde",
    #|    derive(serde::Serialize, serde::Deserialize)
    #|)]
    #|pub struct Config<'a> {
    #|    pub name: &'a str,
    #|    pub sizes: Vec<usize>,
    #|}
    #|
    #|impl Shape {
    #|    /// The area.
    #|    pub fn area(&self) -> f64 {
    #|        match self {
    #|            Shape::Circle { radius } => std::f64::consts::PI * radius * radius,
    #|            Shape::Rect(w, h) => w * h,
    #|            Shape::Empty => 0.0,
    #|        }
    #|    }
    #|
    #|    pub fn describe(&self, verbose: bool) -> String {
    #|        let kind = match self {
    #|            Shape::Circle { .. } => "circle",
    #|            Shape::Rect(..) | Shape::Empty => {
    #|                if verbose {
    #|                    "polygon"
    #|                } else {
    #|                    "shape"
    #|                }
    #|            }
    #|        };
    #|        format!("{} with area {:.2}", kind, self.area())
    #|    }
    #|}
    #|
    #|impl<T> Display for Wrapper<T>
    #|where
    #|    T: Display + Clone,
    #|    Self: Sized,
    #|{
    #|    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
    #|        write!(f, "[{}]", self.0)
    #|    }
    #|}
    #|
    #|trait Store {
    #|    fn get<K>(&self, key: K) -> Option<String>
    #|    where
    #|        K: AsRef<str>;
    #|    fn len(&self) -> usize;
    #|}
    #|
    #|fn process(
    #|    items: &[Item],
    #|    lookup: &HashMap<String, usize>,
    #|    limit: usize,
    #|) -> Result<Vec<usize>, Error> {
    #|    let total = items
    #|        .iter()
    #|        .filter(|item| item.enabled)
    #|        .map(|item| {
    #|            let base = lookup.get(&item.name).copied().unwrap_or(0);
    #|            base * item.weight
    #|        })
    #|        .collect::<Vec<_>>();
    #|    let ok = total.len() < limit
    #|        && total.iter().all(|n| *n > 0)
    #|        || limit == 0;
    #|    if total.is_empty()
    #|        && limit > 0
    #|    {
    #|        return Err(Error::Empty);
    #|    }
    #|    let message =
    #|        "a long message that does not fit on the line of its binding";
    #|    let config = Config {
    #|        name: "x",
    #|        ..Default::default()
    #|    };
    #|    for (i, n) in total.iter().enumerate() {
    #|        match n {
    #|            0 => continue,
    #|            1..=9 => {
    #|                println!("{}: {}", i, n);
    #|            }
    #|            _ if ok =>
    #|                eprintln!("{}: {} is large, and the message is long", i, n),
    #|            _ => break,
    #|        }
    #|    }
    #|    let handle = std::thread::spawn(move || {
    #|        compute(
    #|            &config,
    #|            message,
    #|        )
    #|    });
    #|    'outer: loop {
    #|        break 'outer;
    #|    }
    #|    Ok(total)
    #|}
    #|
    #|macro_rules! square {
    #|    ($x:expr) => {
    #|        $x * $x
    #|    };
    #|}
    #|
    #|#[cfg(test)]
    #|mod tests {
    #|    use super::*;
    #|
    #|    #[test]
    #|    fn works() {
    #|        assert_eq!(
    #|            square!(3),
    #|            9,
    #|        );
    #|    }
    #|}
  assert_eq(reindent(flatten(rust)), rust)
}

///|
test "where clauses, closures and macro repetitions" {
  let rust =
    #|fn dump<I>(it: I)
    #|where
    #|    I: Iterator,
    #|    I::Item: std::fmt::Debug,
    #|    Vec<I>: Send,
    #|    for<'a> &'a I: IntoIterator,
    #|    DB: Database,
    #|    'a: 'b,
    #|    T: ?Sized,
    #|{
    #|    consume(it);
    #|}
    #|fn next() {}
    #|
    #|fn g(
    #|    str: &str,
    #|    limit: usize,
    #|) {}
    #|
    #|struct Packet<'a> {
    #|    tag: u32,
    #|    str: &'a str,
    #|    flags: u32,
    #|}
    #|
    #|fn f() {
    #|    let x = option.map_or_else(
    #|        || default_value(),
    #|        |v| v.to_string(),
    #|    );
    #|    let y = thread::spawn(
    #|        a,
    #|        || {
    #|            work();
    #|        },
    #|    );
    #|    let ok = a
    #|        || b;
    #|    'outer: loop {
    #|        break 'outer;
    #|    }
    #|    let s = Self::helper();
    #|    Foo::new()
    #|}
    #|
    #|macro_rules! list {
    #|    ($($x:expr),*) => {{
    #|        let mut v = Vec::new();
    #|        $(
    #|            v.push($x);
    #|        )*
    #|        v
    #|    }};
    #|}
  assert_eq(reindent(flatten(rust)), rust)
}

///|
test "comments and strings that span lines are kept" {
  let rust =
    #|fn f() {
    #|/**
    #| * A doc comment's stars line up.
    #| */
    #|let s = "a string
    #|        that spans lines {
    #|  kept as it is";
    #|let r = r#"raw
    #|  ( kept"#;
    #|/* outer /* nested */
    #|      still a comment */
    #|g();
    #|}
  inspect(
    reindent(rust),
    content=(
      #|fn f() {
      #|    /**
      #|     * A doc comment's stars line up.
      #|     */
      #|    let s = "a string
      #|        that spans lines {
      #|  kept as it is";
      #|    let r = r#"raw
      #|  ( kept"#;
      #|    /* outer /* nested */
      #|      still a comment */
      #|    g();
      #|}
    ),
  )
}

///|
test "electric input" {
  let electric = @rust.mode().tokenizer().indent_rules().unwrap().electric()
  assert_eq(
    ["    }", "  )", "  ]", "{", "    .", "    ..", "x }", "x.", "   ..."].map(s => {
      electric.matches(s)
    }),
    [true, true, true, true, true, true, false, false, false],
  )
}
