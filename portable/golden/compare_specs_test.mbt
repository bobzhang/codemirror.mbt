// Compare the native specification and wiki modes (ASN.1, DTD, EBNF,
// PEG.js, IDL, Web IDL, TTCN-3 and its configuration files, the mscgen
// family, TiddlyWiki and Tiki) with the CodeMirror snapshots of the same
// samples. Each difference is reviewed in the mode's README.

///|
fn compare_specs(it : @test.Test, language : String, source : String) -> Unit {
  it.write(compare(language, source))
}

///|
test "compare/asn1" (it : @test.Test) {
  compare_specs(it, "asn1", @corpus.sample_asn1)
  it.snapshot(filename="compare-asn1.txt")
}

///|
test "compare/dtd" (it : @test.Test) {
  compare_specs(it, "dtd", @corpus.sample_dtd)
  it.snapshot(filename="compare-dtd.txt")
}

///|
test "compare/ebnf" (it : @test.Test) {
  compare_specs(it, "ebnf", @corpus.sample_ebnf)
  it.snapshot(filename="compare-ebnf.txt")
}

///|
/// The JavaScript in actions highlights once a native JavaScript mode is
/// registered; until then it is a string.
test "compare/pegjs" (it : @test.Test) {
  compare_specs(it, "pegjs", @corpus.sample_pegjs)
  it.snapshot(filename="compare-pegjs.txt")
}

///|
test "compare/idl" (it : @test.Test) {
  compare_specs(it, "idl", @corpus.sample_idl)
  it.snapshot(filename="compare-idl.txt")
}

///|
test "compare/webidl" (it : @test.Test) {
  compare_specs(it, "webidl", @corpus.sample_webidl)
  it.snapshot(filename="compare-webidl.txt")
}

///|
test "compare/ttcn" (it : @test.Test) {
  compare_specs(it, "ttcn", @corpus.sample_ttcn)
  it.snapshot(filename="compare-ttcn.txt")
}

///|
test "compare/ttcn-cfg" (it : @test.Test) {
  compare_specs(it, "ttcn-cfg", @corpus.sample_ttcn_cfg)
  it.snapshot(filename="compare-ttcn-cfg.txt")
}

///|
/// Mscgen and its Xù and MsGenny dialects on the shared sample, in one file.
test "compare/mscgen" (it : @test.Test) {
  for dialect in ["mscgen", "xu", "msgenny"] {
    compare_specs(it, dialect, @corpus.sample_mscgen)
    it.write("\n")
  }
  it.snapshot(filename="compare-mscgen.txt")
}

///|
test "compare/tiddlywiki" (it : @test.Test) {
  compare_specs(it, "tiddlywiki", @corpus.sample_tiddlywiki)
  it.snapshot(filename="compare-tiddlywiki.txt")
}

///|
test "compare/tiki" (it : @test.Test) {
  compare_specs(it, "tiki", @corpus.sample_tiki)
  it.snapshot(filename="compare-tiki.txt")
}

///|
/// Every specification and wiki mode, from every state it reaches on any
/// golden sample, over every line of every sample and every prefix and
/// suffix of its own sample's lines: tokens stay in order and in range.
test "specification modes survive every sample" {
  let own = [
    ("asn1", @corpus.sample_asn1),
    ("dtd", @corpus.sample_dtd),
    ("ebnf", @corpus.sample_ebnf),
    ("pegjs", @corpus.sample_pegjs),
    ("idl", @corpus.sample_idl),
    ("webidl", @corpus.sample_webidl),
    ("ttcn", @corpus.sample_ttcn),
    ("ttcn-cfg", @corpus.sample_ttcn_cfg),
    ("mscgen", @corpus.sample_mscgen),
    ("xu", @corpus.sample_mscgen),
    ("msgenny", @corpus.sample_mscgen),
    ("tiddlywiki", @corpus.sample_tiddlywiki),
    ("tiki", @corpus.sample_tiki),
  ]
  let sink = @syntax.TokenSink::new(Abort)
  fn check(
    tokenizer : @syntax.Tokenizer,
    line : StringView,
    state : @syntax.TokenizerState,
  ) -> Unit raise {
    let _ = tokenizer.tokenize_line(line, state, sink)
    let mut last = 0
    for token in sink.take() {
      assert_true(token.start >= last && token.end <= line.length())
      last = token.end
    }
  }

  for entry in own {
    let (language, sample) = entry
    let tokenizer = @languages.tokenizer(language).unwrap()
    let states = [tokenizer.initial]
    for case in @corpus.all_cases {
      for state in tokenizer.tokenize_lines(@syntax.lines(case.1)[:], Abort).1 {
        if !states.contains(state) {
          states.push(state)
        }
      }
    }
    for state in states {
      for case in @corpus.all_cases {
        for line in @syntax.lines(case.1) {
          check(tokenizer, line, state)
        }
      }
      for line in @syntax.lines(sample) {
        for i in 0..<line.length() {
          check(tokenizer, line[:i], state)
          check(tokenizer, line[i:], state)
        }
      }
    }
  }
}

///|
/// Random text built from the delimiters these modes track.
test "specification modes survive random input" {
  let alphabet = "\"'`{}()[]<>/\\%?:=@!-|&;,.*+#^~_$ \tabxAZ019\n\n\n"
  let words = [
    "/*", "*/", "(*", "*)", "--", "::=", "<!--", "-->", "<?", "?>", "<!ELEMENT",
    "<!ATTLIST", "{{{", "}}}", "/%", "%/", "<<", ">>", "''", "//", "__", "~np~",
    "~/np~", "~pp~", "{PLUGIN(", "||", "::", "[[", "]]", "\"\"", "x-", "<<=>>",
  ]
  let mut seed = 20261219
  fn next() -> Int32 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    seed
  }

  for
    language in [
      "asn1", "dtd", "ebnf", "pegjs", "idl", "webidl", "ttcn", "ttcn-cfg", "mscgen",
      "xu", "msgenny", "tiddlywiki", "tiki",
    ] {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for _ in 0..<300 {
      let buf = StringBuilder()
      for _ in 0..<(next() % 200) {
        if next() % 5 == 0 {
          buf.write_string(words[next() % words.length()])
        } else {
          buf.write_char(
            alphabet[next() % alphabet.length()].to_int().unsafe_to_char(),
          )
        }
      }
      let source = buf.to_string()
      let texts = @syntax.lines(source)
      for i, tokens in tokenizer.tokenize(source) {
        let mut last = 0
        for token in tokens {
          assert_true(token.start >= last && token.end <= texts[i].length())
          last = token.end
        }
      }
    }
  }
}
