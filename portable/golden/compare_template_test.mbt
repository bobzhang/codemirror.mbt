// Compare the native template modes (Handlebars, Django, Jinja2, Twig,
// Smarty, Soy, Tornado and Velocity) with the CodeMirror snapshots of the
// same samples, using `compare` from `compare_test.mbt`. The native modes
// highlight the text between template tags as HTML, through the registry's
// `html`, where several CodeMirror modes left it plain. The differences are
// reviewed in `portable/syntax/template/README.md`.

///|
/// The golden sample of `language` in `@corpus.all_cases`.
fn template_sample(language : String) -> String {
  for case in @corpus.all_cases {
    let (name, source) = case
    if name == language {
      return source
    }
  }
  abort("no golden case for \{language}")
}

///|
test "compare/handlebars" (it : @test.Test) {
  it.write(compare("handlebars", template_sample("handlebars")))
  it.snapshot(filename="compare-handlebars.txt")
}

///|
test "compare/django" (it : @test.Test) {
  it.write(compare("django", template_sample("django")))
  it.snapshot(filename="compare-django.txt")
}

///|
test "compare/jinja2" (it : @test.Test) {
  it.write(compare("jinja2", template_sample("jinja2")))
  it.snapshot(filename="compare-jinja2.txt")
}

///|
test "compare/twig" (it : @test.Test) {
  it.write(compare("twig", template_sample("twig")))
  it.snapshot(filename="compare-twig.txt")
}

///|
test "compare/smarty" (it : @test.Test) {
  it.write(compare("smarty", template_sample("smarty")))
  it.snapshot(filename="compare-smarty.txt")
}

///|
test "compare/soy" (it : @test.Test) {
  it.write(compare("soy", template_sample("soy")))
  it.snapshot(filename="compare-soy.txt")
}

///|
test "compare/tornado" (it : @test.Test) {
  it.write(compare("tornado", template_sample("tornado")))
  it.snapshot(filename="compare-tornado.txt")
}

///|
test "compare/velocity" (it : @test.Test) {
  it.write(compare("velocity", template_sample("velocity")))
  it.snapshot(filename="compare-velocity.txt")
}
