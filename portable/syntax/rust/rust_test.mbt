///|
fn show(source : String) -> String {
  @syntax.render(source, @rust.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|//! Crate doc
        #|use std::collections::HashMap;
        #|/// Doc comment
        #|#[derive(Debug, Clone, PartialEq)]
        #|pub struct Point<T: Copy> { x: T, y: T }
        #|impl<T: Copy + std::ops::Add<Output = T>> Point<T> {
        #|    pub const fn new(x: T, y: T) -> Self { Self { x, y } }
        #|    fn sum(&self) -> T { self.x + self.y }
        #|}
        #|pub enum Shape { Circle(f64), Rect { w: f64, h: f64 } }
        #|fn main() -> Result<(), Box<dyn std::error::Error>> {
        #|    let mut map: HashMap<&str, i32> = HashMap::new();
        #|    let n = 0x1F_u32 + 0b1010 + 1_000;
        #|    let f = 1.5e3_f64;
        #|    let s = "escaped \"quote\"\n";
        #|    let raw = r#"raw "string""#;
        #|    let c = 'c'; let b = b'x';
        #|    /* block /* nested */ comment */
        #|    for (i, v) in [1, 2, 3].iter().enumerate() { map.insert("k", i as i32 * v); }
        #|    match Shape::Circle(1.0) { Shape::Circle(r) if r > 0.0 => println!("{r}"), _ => {} }
        #|    let lifetime: &'static str = "static";
        #|    unsafe { std::ptr::null::<u8>(); }
        #|    Ok(())
        #|}
        #|
      ),
    ),
    content=(
      #|1|[comment+doc //! Crate doc]
      #|2|[keyword use] [meta std][punctuation ::][meta collections][punctuation ::][type HashMap][punctuation ;]
      #|3|[comment+doc /// Doc comment]
      #|4|[meta #[derive][punctuation (][type Debug][punctuation ,] [type Clone][punctuation ,] [type PartialEq][punctuation )][meta ]]
      #|5|[keyword pub] [keyword struct] [type+declaration Point][punctuation <][type T][punctuation :] [type Copy][punctuation >] [punctuation {] [variable x][punctuation :] [type T][punctuation ,] [variable y][punctuation :] [type T] [punctuation }]
      #|6|[keyword impl][punctuation <][type T][punctuation :] [type Copy] [operator +] [meta std][punctuation ::][meta ops][punctuation ::][type Add][punctuation <][type Output] [operator =] [type T][punctuation >>] [type Point][punctuation <][type T][punctuation >] [punctuation {]
      #|7|    [keyword pub] [keyword const] [keyword fn] [function+declaration new][punctuation (][variable x][punctuation :] [type T][punctuation ,] [variable y][punctuation :] [type T][punctuation )] [operator ->] [type+builtin Self] [punctuation {] [type+builtin Self] [punctuation {] [variable x][punctuation ,] [variable y] [punctuation }] [punctuation }]
      #|8|    [keyword fn] [function+declaration sum][punctuation (][operator &][variable+builtin self][punctuation )] [operator ->] [type T] [punctuation {] [variable+builtin self][punctuation .][property x] [operator +] [variable+builtin self][punctuation .][property y] [punctuation }]
      #|9|[punctuation }]
      #|10|[keyword pub] [keyword enum] [type+declaration Shape] [punctuation {] [type Circle][punctuation (][type+builtin f64][punctuation ),] [type Rect] [punctuation {] [variable w][punctuation :] [type+builtin f64][punctuation ,] [variable h][punctuation :] [type+builtin f64] [punctuation }] [punctuation }]
      #|11|[keyword fn] [function+declaration main][punctuation ()] [operator ->] [type+builtin Result][punctuation <(),] [type+builtin Box][punctuation <][keyword dyn] [meta std][punctuation ::][meta error][punctuation ::][type Error][punctuation >>] [punctuation {]
      #|12|    [keyword let] [keyword mut] [variable+declaration map][punctuation :] [type HashMap][punctuation <][operator &][type+builtin str][punctuation ,] [type+builtin i32][punctuation >] [operator =] [type HashMap][punctuation ::][function new][punctuation ();]
      #|13|    [keyword let] [variable+declaration n] [operator =] [number 0x1F_u32] [operator +] [number 0b1010] [operator +] [number 1_000][punctuation ;]
      #|14|    [keyword let] [variable+declaration f] [operator =] [number 1.5e3_f64][punctuation ;]
      #|15|    [keyword let] [variable+declaration s] [operator =] [string "escaped ][escape \"][string quote][escape \"\n][string "][punctuation ;]
      #|16|    [keyword let] [variable+declaration raw] [operator =] [string r#"raw "string""#][punctuation ;]
      #|17|    [keyword let] [variable+declaration c] [operator =] [string 'c'][punctuation ;] [keyword let] [variable+declaration b] [operator =] [string b'x'][punctuation ;]
      #|18|    [comment /* block /* nested */ comment */]
      #|19|    [keyword for] [punctuation (][variable i][punctuation ,] [variable v][punctuation )] [keyword in] [punctuation [][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation ].][function iter][punctuation ().][function enumerate][punctuation ()] [punctuation {] [variable map][punctuation .][function insert][punctuation (][string "k"][punctuation ,] [variable i] [keyword as] [type+builtin i32] [operator *] [variable v][punctuation );] [punctuation }]
      #|20|    [keyword match] [type Shape][punctuation ::][type Circle][punctuation (][number 1.0][punctuation )] [punctuation {] [type Shape][punctuation ::][type Circle][punctuation (][variable r][punctuation )] [keyword if] [variable r] [operator >] [number 0.0] [operator =>] [function+builtin println!][punctuation (][string "{r}"][punctuation ),] [keyword _] [operator =>] [punctuation {}] [punctuation }]
      #|21|    [keyword let] [variable+declaration lifetime][punctuation :] [operator &][type 'static] [type+builtin str] [operator =] [string "static"][punctuation ;]
      #|22|    [keyword unsafe] [punctuation {] [meta std][punctuation ::][meta ptr][punctuation ::][function null][punctuation ::<][type+builtin u8][punctuation >();] [punctuation }]
      #|23|    [type+builtin Ok][punctuation (())]
      #|24|[punctuation }]
      #|25|
      #|
    ),
  )
}

///|
test "lines that carry state" {
  inspect(
    show(
      (
        #|let multi = "first
        #|second \u{1F600}";
        #|/* outer /* inner
        #|still */ comment */
        #|let r = br##"raw "# still"##;
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration multi] [operator =] [string "first]
      #|2|[string second ][escape \u{1F600}][string "][punctuation ;]
      #|3|[comment /* outer /* inner]
      #|4|[comment still */ comment */]
      #|5|[keyword let] [variable+declaration r] [operator =] [string br##"raw "# still"##][punctuation ;]
      #|
    ),
  )
}
