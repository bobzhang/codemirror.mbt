# Vue single-file components

`mode(resolve~)` is CodeMirror's `vue`: `htmlmixed` whose `script`,
`style` and `template` elements choose their language with `lang` or
`type`, by CodeMirror's table before `htmlmixed`'s:

- `script`: CoffeeScript for a `lang` containing `coffee` or a
  CoffeeScript MIME type; JavaScript for `lang="babel"`, `text/babel` or
  `text/ecmascript-N`.
- `style`: Stylus, Sass, Less or SCSS by `lang` or `type`.
- `template`: Pug or Handlebars by `lang` or `type`, a whole component
  for `lang="vue-template"`, and otherwise HTML with each one-line
  `{{ ... }}` as meta.

Not in CodeMirror: `lang="ts"` (or `typescript`) is TypeScript and
`lang="tsx"` is TSX; CodeMirror highlighted them as JavaScript.

The plain template is CodeMirror's overlay of an interpolation mode on
HTML. Here the HTML sees the text between interpolations as separate
pieces of its line, with its state carried through, and each
interpolation is meta; an interpolation inside an attribute value or a
script is meta too, as with the overlay.

## Comparison with CodeMirror (300 of 396 units agree)

The differences are the vocabulary of the guest modes (HTML brackets,
`=`, JavaScript, CoffeeScript, Stylus and SCSS punctuation and names) and
one real change: CodeMirror's reference output left the `lang="pug"`
template plain (11 units: `div`, `#app`, `p`, `=`, `msg`), and here Pug
highlights it.
