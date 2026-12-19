///|
fn show(source : String) -> String {
  @syntax.render(source, @puppet.mode().tokenizer().tokenize(source)[:])
}

///|
test "classes, resources and references" {
  inspect(
    show(
      (
        #|# Web server
        #|class apache::vhost (
        #|  String $docroot = '/var/www',
        #|  Optional[Integer] $port = 0x50,
        #|) inherits apache::params {
        #|  include apache, apache::mod::ssl
        #|  package { ['httpd', 'mod_ssl']:
        #|    ensure  => installed,
        #|    require => Yumrepo['base'],
        #|  }
        #|  file { "${docroot}/index.html":
        #|    content => template('apache/index.erb'),
        #|    mode    => '0644',
        #|  } ~> Service['httpd']
        #|  @@nagios_service { "check_${::fqdn}": use => 'generic' }
        #|  if $facts['os']['family'] =~ /^(RedHat|CentOS)$/ and $port != 80 {
        #|    notice("port ${port} on ${facts['os']['name'].downcase}")
        #|  } elsif $port > 1024 / 2 { fail('low') }
        #|  apache::listen { $port: }
        #|  User <<| tag == 'web' |>>
        #|}
        #|define apache::site($name = undef) { }
        #|function apache::url(String $host) >> String { "http://${host}/" }
        #|node /^web\d+$/, 'db.example.com' { include role::web }
      ),
    ),
    content=(
      #|1|[comment # Web server]
      #|2|[keyword class] [type+declaration apache::vhost] [punctuation (]
      #|3|  [type+builtin String] [variable $docroot] [operator =] [string '/var/www'][punctuation ,]
      #|4|  [type+builtin Optional][punctuation [][type+builtin Integer][punctuation ]] [variable $port] [operator =] [number 0x50][punctuation ,]
      #|5|[punctuation )] [keyword inherits] [type apache::params] [punctuation {]
      #|6|  [keyword include] [type apache][punctuation ,] [type apache::mod::ssl]
      #|7|  [type+builtin package] [punctuation {] [punctuation [][string 'httpd'][punctuation ,] [string 'mod_ssl'][punctuation ]:]
      #|8|    [property ensure]  [operator =>] [variable+builtin+readonly installed][punctuation ,]
      #|9|    [property require] [operator =>] [type+builtin Yumrepo][punctuation [][string 'base'][punctuation ],]
      #|10|  [punctuation }]
      #|11|  [type+builtin file] [punctuation {] [string "][variable ${docroot}][string /index.html"][punctuation :]
      #|12|    [property content] [operator =>] [function template][punctuation (][string 'apache/index.erb'][punctuation ),]
      #|13|    [property mode]    [operator =>] [string '0644'][punctuation ,]
      #|14|  [punctuation }] [operator ~>] [type+builtin Service][punctuation [][string 'httpd'][punctuation ]]
      #|15|  [meta @@][type+builtin nagios_service] [punctuation {] [string "check_][variable ${::fqdn}][string "][punctuation :] [property use] [operator =>] [string 'generic'] [punctuation }]
      #|16|  [keyword if] [variable $facts][punctuation [][string 'os'][punctuation ][][string 'family'][punctuation ]] [operator =~] [regexp /^(RedHat|CentOS)$/] [keyword and] [variable $port] [operator !=] [number 80] [punctuation {]
      #|17|    [function notice][punctuation (][string "port ][variable ${port}][string  on ][punctuation ${][variable facts][punctuation [][string 'os'][punctuation ][][string 'name'][punctuation ].][function downcase][punctuation }][string "][punctuation )]
      #|18|  [punctuation }] [keyword elsif] [variable $port] [operator >] [number 1024] [operator /] [number 2] [punctuation {] [function fail][punctuation (][string 'low'][punctuation )] [punctuation }]
      #|19|  [type apache::listen] [punctuation {] [variable $port][punctuation :] [punctuation }]
      #|20|  [type+builtin User] [operator <<|] tag [operator ==] [string 'web'] [operator |>>]
      #|21|[punctuation }]
      #|22|[keyword define] [type+declaration apache::site][punctuation (][variable $name] [operator =] [variable+builtin+readonly undef][punctuation )] [punctuation {] [punctuation }]
      #|23|[keyword function] [function+declaration apache::url][punctuation (][type+builtin String] [variable $host][punctuation )] [operator >>] [type+builtin String] [punctuation {] [string "http://][variable ${host}][string /"] [punctuation }]
      #|24|[keyword node] [regexp /^web\d+$/][punctuation ,] [string 'db.example.com'] [punctuation {] [keyword include] [type role::web] [punctuation }]
      #|
    ),
  )
}

///|
test "comments, strings and heredocs span lines" {
  inspect(
    show(
      (
        #|/* A block
        #|   comment */ $motd = "Welcome to $::fqdn
        #|  \"quoted\" \n"
        #|$single = 'it\'s
        #|two lines'
        #|$text = @("END":json/n)
        #|  Host: ${hostname}
        #|  Port: $port \n
        #|  | END
        #|$raw = @(EOT)
        #|  $not_a_var
        #|  -EOT
        #|notify { $text: }
      ),
    ),
    content=(
      #|1|[comment /* A block]
      #|2|[comment    comment */] [variable $motd] [operator =] [string "Welcome to ][variable $::fqdn]
      #|3|[string   ][escape \"][string quoted][escape \"][string  ][escape \n][string "]
      #|4|[variable $single] [operator =] [string 'it][escape \'][string s]
      #|5|[string two lines']
      #|6|[variable $text] [operator =] [string @("END":json/n)]
      #|7|[string   Host: ][variable ${hostname}]
      #|8|[string   Port: ][variable $port][string  \n]
      #|9|  [string | END]
      #|10|[variable $raw] [operator =] [string @(EOT)]
      #|11|[string   $not_a_var]
      #|12|  [string -EOT]
      #|13|[type+builtin notify] [punctuation {] [variable $text][punctuation :] [punctuation }]
      #|
    ),
  )
}

///|
test "review: an @( that opens no heredoc keeps offsets in step" {
  inspect(
    show(
      (
        #|$x = @() "hello"
        #|$y = 1
        #|$z = @(END:text-plain)
        #|body
        #|END
      ),
    ),
    content=(
      #|1|[variable $x] [operator =] [meta @][punctuation ()] [string "hello"]
      #|2|[variable $y] [operator =] [number 1]
      #|3|[variable $z] [operator =] [string @(END:text-plain)]
      #|4|[string body]
      #|5|[string END]
      #|
    ),
  )
}
