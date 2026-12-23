///|
fn tokens(text : String) -> String {
  let state = @jasmin.State::new()
  text
  .split("\n")
  .map(line => {
    let source = line.to_owned()
    state
    .tokenize_line(source, tab_size=4)
    .map(span => {
      let body = source[span.start:span.end].to_owned()
      match span.style {
        Some(style) => "[\{style} \{body}]"
        None => body
      }
    })
    .join("")
  })
  .join("\n")
}

///|
test "functions, storage, types and memory" {
  inspect(
    tokens(
      (
        #|from Common require "lib/reduce.jinc" as red
        #|param int ROUNDS = 0x1_f + 1_000;
        #|param u8[N] TABLE = {1, 2};
        #|type word = u64; namespace K { fn g() {} }
        #|#[returnaddress="stack", sct="[ x ]"] inline
        #|fn _dot(reg const ptr u64[4] x, #[secret] stack u8 y) -> reg u64 {
        #|  a, b = K::g(x.[u32 2 * i], x.len);
        #|  for i = 0 to ROUNDS { t = [:u64 a + 8 * i]; [#unaligned p] = t; }
        #|  while { t = (32s)a; } (n <s 3 && !cf) { x = ArrayInit(x); }
        #|}
      ),
    ),
    content=(
      #|[keyword from] [variable Common] [keyword require] [string "lib/reduce.jinc"] [variable as] [variable red]
      #|[keyword param] [type int] [def ROUNDS] [operator =] [number 0x1_f] [operator +] [number 1_000];
      #|[keyword param] [type u8][[variable N]] [def TABLE] [operator =] {[number 1], [number 2]};
      #|[keyword type] [def word] [operator =] [type u64]; [keyword namespace] [def K] { [keyword fn] [def g]() {} }
      #|[meta #[][meta returnaddress=][string "stack"][meta , sct=][string "[ x ]"][meta ]] [keyword inline]
      #|[keyword fn] [def _dot]([keyword reg] [keyword const] [keyword ptr] [type u64][[number 4]] [variable x], [meta #[][meta secret][meta ]] [keyword stack] [type u8] [variable y]) [operator ->] [keyword reg] [type u64] {
      #|  [variable a], [variable b] [operator =] [variable K][operator ::][variable g]([variable x].[[type u32] [number 2] [operator *] [variable i]], [variable x].[property len]);
      #|  [keyword for] [variable i] [operator =] [number 0] [keyword to] [variable ROUNDS] { [variable t] [operator =] [[operator :][type u64] [variable a] [operator +] [number 8] [operator *] [variable i]]; [[keyword #unaligned] [variable p]] [operator =] [variable t]; }
      #|  [keyword while] { [variable t] [operator =] ([type 32s])[variable a]; } ([variable n] [operator <s] [number 3] [operator &&] [operator !][variable cf]) { [variable x] [operator =] [builtin ArrayInit]([variable x]); }
      #|}
    ),
  )
}

///|
test "operators, casts and intrinsics" {
  inspect(
    tokens(
      (
        #|x = #VPADD_4u64(a, b); cf, x = #x86_ADC_64(x, y, cf);
        #|r = t if (acc == 0) ; d <<r= 16; d >>s= 3; x ^= y /u 3 %s z;
        #|y = (4u32)[a, b] >>r 2 >= 3 <=u 4 != -1; ?{}, r = x +64u y || true;
        #|(64ui)x; 0b10 0o7 3u 5u8 0x n -> é 😀
      ),
    ),
    content=(
      #|[variable x] [operator =] [builtin #VPADD_4u64]([variable a], [variable b]); [variable cf], [variable x] [operator =] [builtin #x86_ADC_64]([variable x], [variable y], [variable cf]);
      #|[variable r] [operator =] [variable t] [keyword if] ([variable acc] [operator ==] [number 0]) ; [variable d] [operator <<r=] [number 16]; [variable d] [operator >>s=] [number 3]; [variable x] [operator ^=] [variable y] [operator /u] [number 3] [operator %s] [variable z];
      #|[variable y] [operator =] ([type 4u32])[[variable a], [variable b]] [operator >>r] [number 2] [operator >=] [number 3] [operator <=u] [number 4] [operator !=] [operator -][number 1]; [operator ?]{}, [variable r] [operator =] [variable x] [operator +][type 64u] [variable y] [operator ||] [atom true];
      #|([type 64ui])[variable x]; [number 0b10] [number 0o7] [number 3][variable u] [number 5][type u8] [number 0][variable x] [variable n] [operator ->] [error é] [error 😀]
    ),
  )
}

///|
test "comments nest and strings span lines" {
  inspect(
    tokens(
      (
        #|/* a /* b */ // c
        #|  "d */ x /* */ // y */
        #|exec "a\"b
        #|  c" fn
        #|// d /*
        #|f
      ),
    ),
    content=(
      #|[comment /* a /* b */ // c]
      #|[comment   "d */] [variable x] [comment /* */] [comment // y */]
      #|[keyword exec] [string "a\"b]
      #|[string   c"] [keyword fn]
      #|[comment // d /*]
      #|[def f]
    ),
  )
}

///|
test "indentation follows brackets" {
  let source =
    #|export fn f(
    #|  reg u64 x
    #|) -> reg u64 {
    #|  while (x > 0) {
    #|    x = g(x,
    #|      1);
    #|    if x == 1 { x = 0; }
    #|  }
    #|  return x;
    #|}
    #|fn g() {}
  let state = @jasmin.State::new()
  let result = source
    .split("\n")
    .map(line => {
      let body = line.trim().to_owned()
      let line = " ".repeat(state.indent(body).unwrap_or(0)) + body
      ignore(state.tokenize_line(line))
      line
    })
    .join("\n")
  assert_eq(result, source)
  ignore(state.tokenize_line("/* comment"))
  assert_eq(state.indent(""), None)
}

///|
test "a copied state is independent" {
  let state = @jasmin.State::new()
  ignore(state.tokenize_line("fn f() { g("))
  let copy = state.copy()
  ignore(state.tokenize_line(") }"))
  assert_eq(state.indent(""), Some(0))
  assert_eq(copy.indent(""), Some(2))
}
