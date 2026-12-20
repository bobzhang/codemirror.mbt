///|
/// `text` re-indented, checking that re-indenting again changes nothing.
fn reindent(dialect : Dialect, text : String) -> String raise {
  let tokenizer = @css.mode(dialect~).tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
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
test "everyday CSS" {
  let css =
    #|:root {
    #|  --gap: 8px;
    #|}
    #|.grid,
    #|.list > li:hover,
    #|.card::before {
    #|  display: grid;
    #|  grid-template-areas:
    #|    "head head"
    #|    "side main";
    #|  grid-template-columns: repeat(
    #|    auto-fill,
    #|    minmax(120px, 1fr)
    #|  );
    #|  transition: opacity 0.2s ease,
    #|    transform 0.2s ease;
    #|  background: url("data:image/png;base64,{(") no-repeat;
    #|}
    #|@media (min-width: 600px) and
    #|  (max-width: 900px) {
    #|  .grid {
    #|    gap: var(--gap);
    #|  }
    #|}
    #|@font-face {
    #|  font-family: "X";
    #|  src: url(x.woff2) format("woff2"),
    #|    url(x.woff) format("woff");
    #|}
  assert_eq(reindent(Css, flatten(css)), css)
}

///|
test "everyday SCSS" {
  let scss =
    #|@use "sass:math";
    #|$breakpoints: (
    #|  small: 576px,
    #|  large: 992px,
    #|);
    #|.btn {
    #|  padding: math.div($gap, 2);
    #|  &:hover {
    #|    color: red;
    #|  }
    #|  &--primary {
    #|    @include button-variant(
    #|      $background: $primary,
    #|      $border: $primary
    #|    );
    #|  }
    #|  @each $name, $size in $breakpoints {
    #|    .w-#{$name} { width: $size; }
    #|  }
    #|  // a line comment {
    #|  margin: 0;
    #|}
  assert_eq(reindent(Scss, flatten(scss)), scss)
}

///|
test "block comments are left as they are" {
  let css =
    #|a {
    #|  /* one
    #|       two */
    #|  b: c;
    #|}
  assert_eq(reindent(Css, css), css)
}

///|
test "review cases" {
  // `} @else {` after a value missing its `;` ends the value.
  let scss =
    #|.card {
    #|  @if $dark {
    #|    color: white
    #|  } @else {
    #|    color: black;
    #|  }
    #|  padding: 0;
    #|}
  assert_eq(reindent(Scss, flatten(scss)), scss)
  // A value continued through `), f(` keeps its declaration's column.
  let css =
    #|.hero {
    #|  background:
    #|    linear-gradient(
    #|      red, blue
    #|    ), linear-gradient(
    #|      black, transparent
    #|    );
    #|  color: white;
    #|}
    #|@media screen
    #|{
    #|  a {
    #|    b: c;
    #|  }
    #|}
  assert_eq(reindent(Css, flatten(css)), css)
  // Typing `{` or a closer alone re-indents the line.
  let electric = @css.mode().tokenizer().indent_rules().unwrap().electric()
  assert_true(electric.matches("  {"))
  assert_true(electric.matches("  }"))
  assert_false(electric.matches("  a {"))
}
