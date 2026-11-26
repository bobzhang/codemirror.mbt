// Sample texts per MIME type, for token comparisons.
window.SAMPLES = {
  "text/x-factor": "USING: kernel math ;\nIN: foo\n! comment\n: sq ( x -- y ) dup * ; inline\n\"str\\\" ing\" 12 3.5 -1/2 t f\n[ 1 + ] map\nTUPLE: point x y ;\nM: point foo x>> ;",
  "text/x-nsis": "; comment\n!define VER \"1.0\"\nName \"App ${VER}\"\nSection \"Main\" SEC01\n  SetOutPath $INSTDIR\n  File /r \"*.*\"\n  ${If} $0 == 1\n    MessageBox MB_OK 'hi'\n  ${EndIf}\nSectionEnd\n/* block\n comment */\nFunction .onInit\n  StrCpy $0 0x1F\nFunctionEnd",
  "text/x-handlebars-template": "{{#if a}}\n  {{! comment }} {{!-- long --}}\n  {{> partial name=\"x\" n=1}}\n  {{{raw}}} {{else}} {{/if}}\n{{foo.bar baz true null 12}}",
  "handlebars-html": "<div class=\"{{cls}}\">\n  {{#each items as |i|}}<b>{{i}}</b>{{/each}}\n</div>",
}
