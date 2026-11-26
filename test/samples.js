// Sample texts per MIME type, for token comparisons.
window.SAMPLES = {
  "text/x-diff": "diff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -1,2 +1,2 @@\n-old line  \n+new line\n context\n\t \n+trail\t",
  "text/x-protobuf": "syntax = \"proto3\";\n// comment\nmessage Foo {\n  required int32 id = 1 [default = -0x1F];\n  optional string name = 2;\n  repeated double v = 3.5e+2;\n  bytes b = 'x''y';\n}\nservice S { rpc Get(Foo) returns (Foo); }",
  "text/x-properties": "# comment\n! bang\n; semi\n[section] after\nkey = value\nkey2: multi \\\n  continued\n  key3=v\n\nother",
  "text/x-toml": "# comment\ntitle = \"TOML \\\"x\\\"\"\n[owner]\nname = 'Tom'\ndob = 1979-05-27T07:32:00Z\n[[arr]]\nports = [ 8001, 8002 ]\nenabled = true\nf = -3.14\n\"quoted key\" = 1",
  "text/x-brainfuck": "++++[>++<-]>. comment here\n# hash\n[ loop comment ]\n,.<>",
  "application/pgp": "-----BEGIN PGP MESSAGE-----\nVersion: GnuPG v2\nComment: hi\n\nhQEMA+/x=\n bad!\n-----END PGP MESSAGE-----\ntrailing",
  "text/x-troff": ".TH TITLE 1\n.SH NAME\n.B bold\n\\fBbold\\fR \\m[red]x\\s+2y \\(em \\*(Tm\n.\\\" comment\n.PP\n.br\ntext-word here",
  "text/x-cmake": "# comment\ncmake_minimum_required(VERSION 3.10)\nproject (Foo)\nset(VAR \"a ${B} \\$c\" 'q')\nif(${X} STREQUAL \"multi\nline\")\n  message($ENV{HOME} 42)\nendif()",
  "text/x-factor": "USING: kernel math ;\nIN: foo\n! comment\n: sq ( x -- y ) dup * ; inline\n\"str\\\" ing\" 12 3.5 -1/2 t f\n[ 1 + ] map\nTUPLE: point x y ;\nM: point foo x>> ;",
  "text/x-nsis": "; comment\n!define VER \"1.0\"\nName \"App ${VER}\"\nSection \"Main\" SEC01\n  SetOutPath $INSTDIR\n  File /r \"*.*\"\n  ${If} $0 == 1\n    MessageBox MB_OK 'hi'\n  ${EndIf}\nSectionEnd\n/* block\n comment */\nFunction .onInit\n  StrCpy $0 0x1F\nFunctionEnd",
  "text/x-handlebars-template": "{{#if a}}\n  {{! comment }} {{!-- long --}}\n  {{> partial name=\"x\" n=1}}\n  {{{raw}}} {{else}} {{/if}}\n{{foo.bar baz true null 12}}",
  "handlebars-html": "<div class=\"{{cls}}\">\n  {{#each items as |i|}}<b>{{i}}</b>{{/each}}\n</div>",
}
