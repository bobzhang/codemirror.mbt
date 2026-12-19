///|
fn show(source : String) -> String {
  @syntax.render(source, @shell.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|#!/bin/bash
        #|export PATH="$HOME/bin:${PATH:-/usr/bin}" # comment
        #|for f in *.txt; do
        #|  n=$((n + 1)) cp -r "$f" "out/$(basename "$f")" 2>&1 | tee -a log
        #|done
        #|greet() { echo 'hi' $'a\tb' `date`; }
        #|cat <<-EOF | grep x \
        #|  --color=auto
        #|	body $USER \$x
        #|	EOF
        #|case "$1" in
        #|  start) run --now ;;
        #|esac
      ),
    ),
    content=(
      #|1|[meta #!/bin/bash]
      #|2|[function+builtin export] [variable+declaration PATH][operator =][string "][variable $HOME][string /bin:][variable ${PATH][operator :-]/usr/bin[variable }][string "] [comment # comment]
      #|3|[keyword for] [variable+declaration f] [keyword in] *.txt[punctuation ;] [keyword do]
      #|4|  [variable+declaration n][operator =][punctuation $((][variable n] [operator +] [number 1][punctuation ))] [function cp] [attribute -r] [string "][variable $f][string "] [string "out/][escape $(][function basename] [string "][variable $f][string "][escape )][string "] [operator 2>&][number 1] [operator |] [function tee] [attribute -a] log
      #|5|[keyword done]
      #|6|[function+declaration greet][punctuation ()] [keyword {] [function+builtin echo] [string 'hi'] [string $'a][escape \t][string b'] [punctuation `][function date][punctuation `;] [keyword }]
      #|7|[function cat] [string <<-EOF] [operator |] [function grep] x [punctuation \]
      #|8|  [attribute --color]=auto
      #|9|[string 	body ][variable $USER][string  ][escape \$][string x]
      #|10|	[string EOF]
      #|11|[keyword case] [string "][variable $1][string "] [keyword in]
      #|12|  start[punctuation )] [function run] [attribute --now] [punctuation ;;]
      #|13|[keyword esac]
      #|
    ),
  )
}
