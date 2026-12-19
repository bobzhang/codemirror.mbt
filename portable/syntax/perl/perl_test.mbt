///|
fn show(source : String) -> String {
  @syntax.render(source, @perl.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|package My::Thing;
        #|use parent -norequire, 'Base';
        #|sub new { my ($class, %args) = @_; return bless { %args, n => 0 }, $class }
        #|my @w = qw(a b c); my $n = scalar(@w) % 2;
        #|(my $t = $s) =~ s{(\w+)}
        #|  {\u$1}gx;
        #|print STDERR <<"EOT", <<'RAW';
        #|Hello $name\n
        #|EOT
        #|$not interpolated
        #|RAW
        #|$h{key} = $x->{list}[0] . My::Thing->new(1) . main::helper(2);
        #|
        #|=head1 NAME
        #|
        #|=cut
        #|__DATA__
        #|raw
      ),
    ),
    content=(
      #|1|[keyword package] [type My::Thing][punctuation ;]
      #|2|[keyword use] [type parent] [operator -][function norequire][punctuation ,] [string 'Base'][punctuation ;]
      #|3|[keyword sub] [function+declaration new] [punctuation {] [keyword my] [punctuation (][variable+declaration $class][punctuation ,] [variable+declaration %args][punctuation )] [operator =] [variable+builtin @_][punctuation ;] [keyword return] [function+builtin bless] [punctuation {] [variable %args][punctuation ,] [property n] [operator =>] [number 0] [punctuation },] [variable $class] [punctuation }]
      #|4|[keyword my] [variable+declaration @w] [operator =] [string qw(a b c)][punctuation ;] [keyword my] [variable+declaration $n] [operator =] [function+builtin scalar][punctuation (][variable @w][punctuation )] [operator %] [number 2][punctuation ;]
      #|5|[punctuation (][keyword my] [variable+declaration $t] [operator =] [variable $s][punctuation )] [operator =~] [regexp s{(\w+)}]
      #|6|  [string {][escape \u][variable $1][string }][regexp gx][punctuation ;]
      #|7|[function+builtin print] [variable+builtin STDERR] [string <<"EOT"][punctuation ,] [string <<'RAW'][punctuation ;]
      #|8|[string Hello ][variable $name][escape \n]
      #|9|[string EOT]
      #|10|[string $not interpolated]
      #|11|[string RAW]
      #|12|[variable $h][punctuation {][property key][punctuation }] [operator =] [variable $x][operator ->][punctuation {][property list][punctuation }[][number 0][punctuation ]] [operator .] [type My::Thing][operator ->][function new][punctuation (][number 1][punctuation )] [operator .] [type main][punctuation ::][function helper][punctuation (][number 2][punctuation );]
      #|13|
      #|14|[comment+doc =head1 NAME]
      #|15|
      #|16|[comment+doc =cut]
      #|17|[comment __DATA__]
      #|18|[comment raw]
      #|
    ),
  )
}
