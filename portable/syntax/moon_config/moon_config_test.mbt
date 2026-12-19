///|
fn show(text : String) -> String {
  @syntax.render(text, @moon_config.mode().tokenizer().tokenize(text))
}

// The first five tests are openseek's moon config lexer tests
// (editor/syntax/lang_moon_config/lexer_test.mbt), with the same sources.
// The README lists the tag mapping and the deliberate differences.

///|
test "openseek: moon.mod" {
  inspect(
    show(
      (
        #|name = "moonbitlang/editor"
        #|version = "0.4.4"
        #|import {
        #|  "moonbitlang/async@0.18.1",
        #|}
        #|options(
        #|  "preferred-target": "js",
        #|)
      ),
    ),
    content=(
      #|1|[property name] [operator =] [string "moonbitlang/editor"]
      #|2|[property version] [operator =] [string "0.4.4"]
      #|3|[keyword import] [punctuation {]
      #|4|  [string "moonbitlang/async@0.18.1"][punctuation ,]
      #|5|[punctuation }]
      #|6|[function options][punctuation (]
      #|7|  [string "preferred-target"][punctuation :] [string "js"][punctuation ,]
      #|8|[punctuation )]
      #|
    ),
  )
}

///|
test "openseek: moon.pkg" {
  inspect(
    show(
      (
        #|// Browser-only language package
        #|import {
        #|  "moonbitlang/editor/syntax" @syntax,
        #|} for "test"
        #|warnings = "+unnecessary_annotation"
        #|supported_targets = "js"
        #|options(
        #|  "is-main": true,
        #|)
      ),
    ),
    content=(
      #|1|[comment // Browser-only language package]
      #|2|[keyword import] [punctuation {]
      #|3|  [string "moonbitlang/editor/syntax"] [meta @syntax][punctuation ,]
      #|4|[punctuation }] [keyword for] [string "test"]
      #|5|[property warnings] [operator =] [string "+unnecessary_annotation"]
      #|6|[property supported_targets] [operator =] [string "js"]
      #|7|[function options][punctuation (]
      #|8|  [string "is-main"][punctuation :] [variable+builtin+readonly true][punctuation ,]
      #|9|[punctuation )]
      #|
    ),
  )
}

///|
test "openseek: legacy declarations and config vocabulary" {
  inspect(
    show(
      (
        #|module "demo/app"
        #|package demo/app
        #|rule(command: "moon", targets: ["js", "native"]);
        #|import "legacy" as @legacy
        #|enabled = false
      ),
    ),
    content=(
      #|1|[keyword module] [string "demo/app"]
      #|2|[keyword package] [variable demo][punctuation /][variable app]
      #|3|[function rule][punctuation (][property command][punctuation :] [string "moon"][punctuation ,] [property targets][punctuation :] [punctuation [][string "js"][punctuation ,] [string "native"][punctuation ]);]
      #|4|[keyword import] [string "legacy"] [keyword as] [meta @legacy]
      #|5|[property enabled] [operator =] [variable+builtin+readonly false]
      #|
    ),
  )
}

///|
test "openseek: configuration state is always line-local" {
  let tokenizer = @moon_config.mode().tokenizer()
  let sink = @syntax.TokenSink::new(Abort)
  let after = tokenizer.tokenize_line(
    "name = \"unterminated",
    tokenizer.initial,
    sink,
  )
  assert_true(after == tokenizer.initial)
  inspect(
    sink.tokens().length(),
    content=(
      #|3
    ),
  )
}

///|
test "openseek: word classification covers the vocabulary" {
  inspect(
    show("import for module package options rule dev_build as true false other"),
    content=(
      #|1|[keyword import] [keyword for] [keyword module] [keyword package] [function options] [function rule] [function dev_build] [keyword as] [variable+builtin+readonly true] [variable+builtin+readonly false] [variable other]
      #|
    ),
  )
}

///|
test "openseek: word classification keeps prefixed identifiers" {
  inspect(
    show(
      (
        #|imported = true
        #|format = false
        #|module_name = "demo"
        #|options-extra = 1
        #|dev_build-extra = 2
        #|asymmetric = 3
      ),
    ),
    content=(
      #|1|[property imported] [operator =] [variable+builtin+readonly true]
      #|2|[property format] [operator =] [variable+builtin+readonly false]
      #|3|[property module_name] [operator =] [string "demo"]
      #|4|[property options-extra] [operator =] [number 1]
      #|5|[property dev_build-extra] [operator =] [number 2]
      #|6|[property asymmetric] [operator =] [number 3]
      #|
    ),
  )
}

///|
test "moon.work, paths and escapes" {
  inspect(
    show(
      (
        #|members = [
        #|  "./editor", // the editor
        #|  "./portable",
        #|]
        #|import { "moonbitlang/core/list" @list, "a/b" @moonbitlang/x } for "wbtest"
        #|link = "say \"hi\"" / 1_000
      ),
    ),
    content=(
      #|1|[property members] [operator =] [punctuation []
      #|2|  [string "./editor"][punctuation ,] [comment // the editor]
      #|3|  [string "./portable"][punctuation ,]
      #|4|[punctuation ]]
      #|5|[keyword import] [punctuation {] [string "moonbitlang/core/list"] [meta @list][punctuation ,] [string "a/b"] [meta @moonbitlang/x] [punctuation }] [keyword for] [string "wbtest"]
      #|6|[property link] [operator =] [string "say \"hi\""] [punctuation /] [number 1_000]
      #|
    ),
  )
}

///|
test "names" {
  let registry = @syntax.Registry::new(@moon_config.languages())
  for name in ["moon_config", "moon.mod", "moon.pkg", "moon.work"] {
    assert_true(registry.tokenizer(name) is Some(_))
  }
  // A character outside the BMP stays whole.
  let tokens = @moon_config.mode().tokenizer().tokenize("x = 🌟")[0]
  inspect(
    tokens.map(t => "\{t.start}-\{t.end} \{t.tag}").join(" "),
    content=(
      #|0-1 property 2-3 operator 4-6 punctuation
    ),
  )
}
