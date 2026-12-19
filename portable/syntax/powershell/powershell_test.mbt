///|
fn show(source : String) -> String {
  @syntax.render(source, @powershell.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|#requires -Version 5
        #|param([string]$Name = "world", [int]$Count = 0x1F)
        #|function Get-Greeting {
        #|  [CmdletBinding()]
        #|  param([Parameter(Mandatory, Position = 0)][string]$Who)
        #|  return "Hello, $Who! `t$(Get-Date -Format 'yyyy') ${my var} $env:Path ""q"""
        #|}
        #|$items = @(1, 2.5, 3e2, 10MB)
        #|$map = [ordered]@{ Key = 'it''s'; Other = $true }
        #|foreach ($i in $items) { if ($i -GT 1 -and $i -ne 3) { Write-Host $i -ForegroundColor Red } }
        #|Get-ChildItem -Path C:\temp -Recurse | Where-Object { $_.Length -gt 1kb } | % { $_.Name }
        #|ls *.txt 2>&1 | foreach { git status --short $PSItem }
        #|try { throw "oops" } catch [System.IO.IOException] { $_.Exception.Message } finally { }
        #|[Math]::Round(3.14159, 2); [System.Collections.Generic.List[string]]::new()
        #|class Point : Base { [int]$X; [void] Move([int]$dx) { $this.X += $dx } }
        #|& $cmd @splat; . .\lib.ps1
      ),
    ),
    content=(
      #|1|[meta #requires -Version 5]
      #|2|[keyword param][punctuation ([][type+builtin string][punctuation ]][variable $Name] [operator =] [string "world"][punctuation ,] [punctuation [][type+builtin int][punctuation ]][variable $Count] [operator =] [number 0x1F][punctuation )]
      #|3|[keyword function] [function+declaration Get-Greeting] [punctuation {]
      #|4|  [punctuation [][meta CmdletBinding][punctuation ()]]
      #|5|  [keyword param][punctuation ([][meta Parameter][punctuation (][property Mandatory][punctuation ,] [property Position] [operator =] [number 0][punctuation )][][type+builtin string][punctuation ]][variable $Who][punctuation )]
      #|6|  [keyword return] [string "Hello, ][variable $Who][string ! ][escape `t$(][function+builtin Get-Date] [attribute -Format] [string 'yyyy'][escape )][string  ][variable ${my var}][string  ][variable $env:Path][string  ][escape ""][string q][escape ""][string "]
      #|7|[punctuation }]
      #|8|[variable $items] [operator =] [punctuation @(][number 1][punctuation ,] [number 2.5][punctuation ,] [number 3e2][punctuation ,] [number 10MB][punctuation )]
      #|9|[variable $map] [operator =] [punctuation [][type+builtin ordered][punctuation ]@{] [property Key] [operator =] [string 'it][escape ''][string s'][punctuation ;] [property Other] [operator =] [keyword $true] [punctuation }]
      #|10|[keyword foreach] [punctuation (][variable $i] [keyword in] [variable $items][punctuation )] [punctuation {] [keyword if] [punctuation (][variable $i] [operator -GT] [number 1] [operator -and] [variable $i] [operator -ne] [number 3][punctuation )] [punctuation {] [function+builtin Write-Host] [variable $i] [attribute -ForegroundColor] Red [punctuation }] [punctuation }]
      #|11|[function+builtin Get-ChildItem] [attribute -Path] C:\temp [attribute -Recurse] [operator |] [function+builtin Where-Object] [punctuation {] [variable+builtin $_][punctuation .][property Length] [operator -gt] [number 1kb] [punctuation }] [operator |] [function+builtin %] [punctuation {] [variable+builtin $_][punctuation .][property Name] [punctuation }]
      #|12|[function+builtin ls] *.txt [operator 2>&1] [operator |] [function+builtin foreach] [punctuation {] [function git] status [attribute --short] [variable+builtin $PSItem] [punctuation }]
      #|13|[keyword try] [punctuation {] [keyword throw] [string "oops"] [punctuation }] [keyword catch] [punctuation [][variable System][punctuation .][variable IO][punctuation .][type IOException][punctuation ]] [punctuation {] [variable+builtin $_][punctuation .][property Exception][punctuation .][property Message] [punctuation }] [keyword finally] [punctuation {] [punctuation }]
      #|14|[punctuation [][type Math][punctuation ]::][function Round][punctuation (][number 3.14159][punctuation ,] [number 2][punctuation );] [punctuation [][variable System][punctuation .][variable Collections][punctuation .][variable Generic][punctuation .][type List][punctuation [][type+builtin string][punctuation ]]::][function new][punctuation ()]
      #|15|[keyword class] [type+declaration Point] [punctuation :] [type Base] [punctuation {] [punctuation [][type+builtin int][punctuation ]][variable $X][punctuation ;] [punctuation [][type+builtin void][punctuation ]] [function Move][punctuation ([][type+builtin int][punctuation ]][variable $dx][punctuation )] [punctuation {] [variable+builtin $this][punctuation .][property X] [operator +=] [variable $dx] [punctuation }] [punctuation }]
      #|16|[operator &] [variable $cmd] [variable @splat][punctuation ;] [operator .] [function .\lib.ps1]
      #|
    ),
  )
}

///|
test "multi-line comments, strings and here-strings" {
  inspect(
    show(
      (
        #|<#
        #|  .SYNOPSIS block
        #|#> $a = 'one
        #|two' + "x $(
        #|  Get-Date) y
        #|z"
        #|$here = @"
        #|Here $Name $(Get-Item `
        #|  -Path x) "quoted"
        #|"@ + @'
        #|literal $x
        #|'@
        #|Copy-Item -Path a `
        #|  b -Force
        #|Done
      ),
    ),
    content=(
      #|1|[comment <#]
      #|2|[comment   .SYNOPSIS block]
      #|3|[comment #>] [variable $a] [operator =] [string 'one]
      #|4|[string two'] [operator +] [string "x ][escape $(]
      #|5|  [function+builtin Get-Date][escape )][string  y]
      #|6|[string z"]
      #|7|[variable $here] [operator =] [string @"]
      #|8|[string Here ][variable $Name][string  ][escape $(][function+builtin Get-Item] [escape `]
      #|9|  [attribute -Path] x[escape )][string  "quoted"]
      #|10|[string "@] [operator +] [string @']
      #|11|[string literal $x]
      #|12|[string '@]
      #|13|[function+builtin Copy-Item] [attribute -Path] a [escape `]
      #|14|  b [attribute -Force]
      #|15|[function Done]
      #|
    ),
  )
}

///|
test "review: a subexpression in a string keeps the command's argument mode" {
  inspect(
    show(
      (
        #|$s = "$(Get-Date)" + "!"
        #|Write-Host "$(1)" if
        #|git log "$(1)" --oneline
      ),
    ),
    content=(
      #|1|[variable $s] [operator =] [string "][escape $(][function+builtin Get-Date][escape )][string "] [operator +] [string "!"]
      #|2|[function+builtin Write-Host] [string "][escape $(][number 1][escape )][string "] if
      #|3|[function git] log [string "][escape $(][number 1][escape )][string "] [attribute --oneline]
      #|
    ),
  )
}

///|
test "review: #Requires is case-insensitive and a whole word" {
  inspect(
    show(
      (
        #|#Requires -Version 5.1
        #|#requiresfoo
      ),
    ),
    content=(
      #|1|[meta #Requires -Version 5.1]
      #|2|[comment #requiresfoo]
      #|
    ),
  )
}
