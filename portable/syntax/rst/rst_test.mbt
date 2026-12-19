///|
fn show(source : String) -> String {
  let resolve = name => {
    if name == "moonbit" {
      Some(@moonbit.mode().tokenizer())
    } else {
      None
    }
  }
  let tokenizer = @rst.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "sections, inline markup and explicit markup" {
  inspect(
    show(
      (
        #|=====
        #|Title
        #|=====
        #|
        #|Some **strong** and *emphasis* and ``literal`` text, 42 +3 -7 http://example.com/path.
        #|
        #|A :role:`text` and `text`:role: and :math:`x^2 + y` here.
        #|
        #|See |subst|_ and [1]_ and [#note]_ and [CIT2002]_ and link_ and `long link`_.
        #|
        #|.. |subst| image:: foo.png
        #|.. _target: http://x.org
        #|.. [1] Footnote text.
        #|.. [CIT2002] Citation.
        #|.. note:: Admonition
        #|   continued
        #|.. math::
        #|
        #|   \alpha + \beta
        #|
        #|.. code-block:: python
        #|
        #|   def foo(x):
        #|       return x
        #|
        #|.. This is a comment
        #|   still comment
        #|
        #|Literal block::
        #|
        #|   verbatim text
        #|
        #|>>> print(1)
        #|1
        #|
        #|    >>> x = 2
        #|
      ),
    ),
    content=(
      #|1|[heading =====]
      #|2|[heading Title]
      #|3|[heading =====]
      #|4|
      #|5|Some [strong **strong**] and [emphasis *emphasis*] and [string ``literal``] text, 42 +3 -7 [link http://example.com/path].
      #|6|
      #|7|A [meta :][keyword role][meta :`][string text][meta `] and [meta `][string text][meta `:][keyword role][meta :] and [meta :][keyword math][meta :`][variable x][operator ^][number 2] [operator +] [variable y][meta `] here.
      #|8|
      #|9|See [variable |subst|][link _] and [link [1]_] and [link [#note]_] and [link [CIT2002]_] and [link link_] and [link `long link`_].
      #|10|
      #|11|[meta .. ][variable |subst|] [keyword image][meta ::] foo.png
      #|12|[meta .. ][link _target][meta :] [link http://x.org]
      #|13|[meta .. ][link [1]] Footnote text.
      #|14|[meta .. ][link [CIT2002]] Citation.
      #|15|[meta .. ][keyword note][meta ::] Admonition
      #|16|   continued
      #|17|[meta .. ][keyword math][meta ::]
      #|18|
      #|19|   [tag \alpha] [operator +] [tag \beta]
      #|20|
      #|21|[meta .. ][keyword code-block][meta ::] python
      #|22|
      #|23|   [string def foo(x):]
      #|24|   [string     return x]
      #|25|
      #|26|[meta .. ][comment This is a comment]
      #|27|   [comment still comment]
      #|28|
      #|29|Literal block[meta ::]
      #|30|
      #|31|   [string verbatim text]
      #|32|
      #|33|[meta >>>] [string print(1)]
      #|34|1
      #|35|
      #|36|    [meta >>>] [string x = 2]
      #|37|
      #|
    ),
  )
}

///|
test "code blocks embed a resolved language" {
  inspect(
    show(
      (
        #|Subsection
        #|----------
        #|
        #|- item with ``code``
        #|2. numbered \*not emphasis\*
        #|
        #|.. code:: moonbit
        #|   :linenos:
        #|
        #|   fn f() -> Int {
        #|     "s"
        #|   }
        #|
        #|Back to text.
      ),
    ),
    content=(
      #|1|[heading Subsection]
      #|2|[heading ----------]
      #|3|
      #|4|[punctuation -] item with [string ``code``]
      #|5|[punctuation 2.] numbered [escape \*]not emphasis[escape \*]
      #|6|
      #|7|[meta .. ][keyword code][meta ::] moonbit
      #|8|   [attribute :linenos:]
      #|9|
      #|10|   [keyword fn] [function+declaration f][punctuation ()] [operator ->] [type+builtin Int] [punctuation {]
      #|11|     [string "s"]
      #|12|   [punctuation }]
      #|13|
      #|14|Back to text.
      #|
    ),
  )
}
