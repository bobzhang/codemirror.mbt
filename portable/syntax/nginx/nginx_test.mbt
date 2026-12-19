///|
fn show(source : String) -> String {
  @syntax.render(source, @nginx.mode().tokenizer().tokenize(source)[:])
}

///|
test "statements and blocks" {
  inspect(
    show(
      (
        #|# main
        #|worker_processes 4;
        #|http {
        #|  server {
        #|    listen 127.0.0.1:8080 default_server;
        #|    gzip on;
        #|    client_max_body_size 10m;
        #|    location ~* \.php$ {
        #|      if (!-f $request_filename) { return 404; }
        #|      add_header X-Path "/srv/$host\"x" always;
        #|      rewrite ^/(.*)$ /index.php?q=$1 last;
        #|    }
        #|  }
        #|}
      ),
    ),
    content=(
      #|1|[comment # main]
      #|2|[keyword worker_processes] [number 4][punctuation ;]
      #|3|[keyword http] [punctuation {]
      #|4|  [keyword server] [punctuation {]
      #|5|    [keyword listen] 127.0.0.1:8080 default_server[punctuation ;]
      #|6|    [keyword gzip] [variable+builtin+readonly on][punctuation ;]
      #|7|    [keyword client_max_body_size] [number 10m][punctuation ;]
      #|8|    [keyword location] [operator ~*] \.php$ [punctuation {]
      #|9|      [keyword if] [punctuation (][operator !-f] [variable $request_filename][punctuation )] [punctuation {] [keyword return] [number 404][punctuation ;] [punctuation }]
      #|10|      [keyword add_header] X-Path [string "/srv/][variable $host][escape \"][string x"] always[punctuation ;]
      #|11|      [keyword rewrite] ^/(.*)$ /index.php?q=[variable $1] last[punctuation ;]
      #|12|    [punctuation }]
      #|13|  [punctuation }]
      #|14|[punctuation }]
      #|
    ),
  )
}

///|
test "strings and arguments span lines" {
  inspect(
    show(
      (
        #|log_format main '$remote_addr
        #|  "$request"' buffer=32k
        #|  flush=5s;
        #|types { text/html html; }
      ),
    ),
    content=(
      #|1|[keyword log_format] main [string '][variable $remote_addr]
      #|2|[string   "][variable $request][string "'] buffer=32k
      #|3|  flush=5s[punctuation ;]
      #|4|[keyword types] [punctuation {] text/html html[punctuation ;] [punctuation }]
      #|
    ),
  )
}

///|
test "review: an escaped astral character in a string" {
  inspect(
    show(
      (
        #|add_header X "\😀";
        #|listen 80;
      ),
    ),
    content=(
      #|1|[keyword add_header] X [string "][escape \😀][string "][punctuation ;]
      #|2|[keyword listen] [number 80][punctuation ;]
      #|
    ),
  )
}
