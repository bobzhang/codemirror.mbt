///|
fn show(source : String) -> String {
  @syntax.render(source, @stex.mode().tokenizer().tokenize(source)[:])
}

///|
test "a LaTeX document" {
  inspect(
    show(
      (
        #|% LaTeX sample
        #|\documentclass[11pt]{article}
        #|\usepackage{amsmath}
        #|\newcommand{\R}{\mathbb{R}}
        #|\begin{document}
        #|\section*{Intro}\label{sec:intro}
        #|Some \textbf{bold}, see~\ref{sec:intro} and \cite[p.~3]{knuth}.
        #|Inline math $x^2 + y_i = \frac{1}{2}$ and display:
        #|\[ \int_0^\infty e^{-x}\,dx = 1 \]
        #|\begin{equation}
        #|  f(x) = \sum_{n=0}^{N} a_n x^n \quad \text{for } x \in \R
        #|\end{equation}
        #|\begin{verbatim}
        #|raw \text{not parsed} $x$
        #|\end{verbatim} after
        #|Escaped \% percent and \{ braces \}, \verb|\x| and \\
        #|\end{document}
      ),
    ),
    content=(
      #|1|[comment % LaTeX sample]
      #|2|[tag \documentclass][punctuation [][attribute 11pt][punctuation ]{][string article][punctuation }]
      #|3|[tag \usepackage][punctuation {][string amsmath][punctuation }]
      #|4|[tag \newcommand][punctuation {][tag \R][punctuation }{][tag \mathbb][punctuation {]R[punctuation }}]
      #|5|[keyword \begin][punctuation {][type document][punctuation }]
      #|6|[tag \section*][punctuation {]Intro[punctuation }][tag \label][punctuation {][variable+declaration sec:intro][punctuation }]
      #|7|Some [tag \textbf][punctuation {]bold[punctuation }], see~[tag \ref][punctuation {][variable sec:intro][punctuation }] and [tag \cite][punctuation []p.~3[punctuation ]{][variable knuth][punctuation }].
      #|8|Inline math [keyword $][variable x][operator ^][number 2] [operator +] [variable y][operator _][variable i] [operator =] [tag \frac][punctuation {][number 1][punctuation }{][number 2][punctuation }][keyword $] and display:
      #|9|[keyword \[] [tag \int][operator _][number 0][operator ^][tag \infty] [variable e][operator ^][punctuation {][operator -][variable x][punctuation }][escape \,][variable dx] [operator =] [number 1] [keyword \]]
      #|10|[keyword \begin][punctuation {][type equation][punctuation }]
      #|11|  [variable f][punctuation (][variable x][punctuation )] [operator =] [tag \sum][operator _][punctuation {][variable n][operator =][number 0][punctuation }][operator ^][punctuation {][variable N][punctuation }] [variable a][operator _][variable n] [variable x][operator ^][variable n] [tag \quad] [tag \text][punctuation {]for [punctuation }] [variable x] [tag \in] [tag \R]
      #|12|[keyword \end][punctuation {][type equation][punctuation }]
      #|13|[keyword \begin][punctuation {][type verbatim][punctuation }]
      #|14|[string raw \text{not parsed} $x$]
      #|15|[keyword \end][punctuation {][type verbatim][punctuation }] after
      #|16|Escaped [escape \%] percent and [escape \{] braces [escape \}], [tag \verb][string |\x|] and [escape \\]
      #|17|[keyword \end][punctuation {][type document][punctuation }]
      #|
    ),
  )
}

///|
test "a blank line ends inline math" {
  inspect(
    show(
      (
        #|Open $x + 1
        #|y$ still math
        #|$z
        #|
        #|text again
      ),
    ),
    content=(
      #|1|Open [keyword $][variable x] [operator +] [number 1]
      #|2|[variable y][keyword $] still math
      #|3|[keyword $][variable z]
      #|4|
      #|5|text again
      #|
    ),
  )
}

///|
test "options without an argument on the same line" {
  inspect(
    show(
      (
        #|See \cite[p.~3]
        #|{knuth} and \usepackage[utf8]
      ),
    ),
    content=(
      #|1|See [tag \cite][punctuation []p.~3[punctuation ]]
      #|2|[punctuation {]knuth[punctuation }] and [tag \usepackage][punctuation [][attribute utf8][punctuation ]]
      #|
    ),
  )
}

///|
test "minted embeds a resolved language" {
  let resolve = name => {
    if name == "latex" {
      Some(@stex.mode().tokenizer())
    } else {
      None
    }
  }
  let tokenizer = @stex.mode(resolve~).tokenizer()
  let source =
    #|\begin{minted}{latex}
    #|\section{Inner} $x$
    #|
    #|\end{minted}
    #|\begin{lstlisting}[language=Python]
    #|def f(): pass
    #|\end{lstlisting}
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[keyword \begin][punctuation {][type minted][punctuation }{][string latex][punctuation }]
      #|2|[tag \section][punctuation {]Inner[punctuation }] [keyword $][variable x][keyword $]
      #|3|
      #|4|[keyword \end][punctuation {][type minted][punctuation }]
      #|5|[keyword \begin][punctuation {][type lstlisting][punctuation }[][attribute language=Python][punctuation ]]
      #|6|[string def f(): pass]
      #|7|[keyword \end][punctuation {][type lstlisting][punctuation }]
      #|
    ),
  )
}
