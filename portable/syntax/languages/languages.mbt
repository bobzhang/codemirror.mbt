///|
/// Every native language, for a host that wants them all.
///
/// A host that needs only a few builds its own `@syntax.Registry` from
/// their packages' `languages()` instead, so the rest stay out of its
/// bundle.
pub fn all() -> Array[@syntax.Language] {
  [
    ..@moonbit.languages(),
    ..@markdown.languages(),
    ..@mathematica.languages(),
    ..@octave.languages(),
    ..@modelica.languages(),
    ..@yacas.languages(),
    ..@oz.languages(),
    ..@smalltalk.languages(),
    ..@ecl.languages(),
    ..@fcl.languages(),
    ..@mirc.languages(),
    ..@nsis.languages(),
    ..@spreadsheet.languages(),
    ..@xquery.languages(),
    ..@asn1.languages(),
    ..@dtd.languages(),
    ..@ebnf.languages(),
    ..@pegjs.languages(),
    ..@idl.languages(),
    ..@webidl.languages(),
    ..@ttcn.languages(),
    ..@ttcn_cfg.languages(),
    ..@mscgen.languages(),
    ..@tiddlywiki.languages(),
    ..@tiki.languages(),
    ..@haskell.languages(),
    ..@haskell_literate.languages(),
    ..@elm.languages(),
    ..@mllike.languages(),
    ..@erlang.languages(),
    ..@clojure.languages(),
    ..@scheme.languages(),
    ..@commonlisp.languages(),
    ..@julia.languages(),
    ..@r.languages(),
    ..@apl.languages(),
    ..@brainfuck.languages(),
    ..@forth.languages(),
    ..@factor.languages(),
    ..@gas.languages(),
    ..@z80.languages(),
    ..@wast.languages(),
    ..@mumps.languages(),
    ..@cobol.languages(),
    ..@eiffel.languages(),
    ..@dylan.languages(),
    ..@sas.languages(),
    ..@rst.languages(),
    ..@stex.languages(),
    ..@typst.languages(),
    ..@textile.languages(),
    ..@troff.languages(),
    ..@mbox.languages(),
    ..@asciiarmor.languages(),
    ..@sass.languages(),
    ..@stylus.languages(),
    ..@coffeescript.languages(),
    ..@livescript.languages(),
    ..@d.languages(),
    ..@pascal.languages(),
    ..@fortran.languages(),
    ..@verilog.languages(),
    ..@vhdl.languages(),
    ..@crystal.languages(),
    ..@groovy.languages(),
    ..@haxe.languages(),
    ..@protobuf.languages(),
    ..@powershell.languages(),
    ..@vb.languages(),
    ..@vbscript.languages(),
    ..@nginx.languages(),
    ..@cmake.languages(),
    ..@http.languages(),
    ..@puppet.languages(),
    ..@rpm.languages(),
    ..@sieve.languages(),
    ..@asterisk.languages(),
    ..@tcl.languages(),
    ..@gherkin.languages(),
    ..@ntriples.languages(),
    ..@turtle.languages(),
    ..@sparql.languages(),
    ..@cypher.languages(),
    ..@pig.languages(),
    ..@q.languages(),
    ..@solr.languages(),
    ..@clike.languages(),
    ..@rust.languages(),
    ..@go.languages(),
    ..@swift.languages(),
    ..@python.languages(),
    ..@shell.languages(),
    ..@lua.languages(),
    ..@ruby.languages(),
    ..@perl.languages(),
    ..@php.languages(),
    ..@yaml.languages(),
    ..@toml.languages(),
    ..@moon_config.languages(),
    ..@xml.languages(),
    ..@dockerfile.languages(),
    ..@diff.languages(),
    ..@properties.languages(),
    ..@sql.languages(),
    ..@css.languages(),
    ..@javascript.languages(),
    ..@jsx.languages(),
    ..@htmlmixed.languages(),
    ..@htmlembedded.languages(),
    ..@vue.languages(),
    ..@yaml_frontmatter.languages(),
    ..@haml.languages(),
    ..@pug.languages(),
    ..@slim.languages(),
    ..@handlebars.languages(),
    ..@django.languages(),
    ..@jinja2.languages(),
    ..@twig.languages(),
    ..@smarty.languages(),
    ..@soy.languages(),
    ..@tornado.languages(),
    ..@velocity.languages(),
  ]
}

///|
let everything : @syntax.Registry = @syntax.Registry::new(all()) catch {
  clash => abort("@languages.all() lists one name twice: \{clash}")
}

///|
/// A new tokenizer for a language name or alias from `all()`, ASCII
/// case-insensitive, or `None` for a language without a native mode yet.
/// Markdown fences and MoonBit's `// language` blocks resolve their
/// languages here too.
///
/// Each call builds a new tokenizer with its own table of interned states,
/// and the languages it embeds are built for it alone. Give each document
/// its own tokenizer and drop it with the document, so the states a
/// document produced do not outlive it.
pub fn tokenizer(name : String) -> @syntax.Tokenizer? {
  everything.tokenizer(name)
}

///|
/// The names `tokenizer` accepts.
pub fn names() -> Array[String] {
  everything.names()
}
