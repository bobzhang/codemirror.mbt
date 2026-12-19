///|
fn show(source : String) -> String {
  @syntax.render(source, @http.mode().tokenizer().tokenize(source)[:])
}

///|
test "request with headers and body" {
  inspect(
    show(
      (
        #|
        #|POST /path?q=1 HTTP/1.1
        #|Host: example.com
        #|X-Long: first part
        #|  continued
        #|bad header
        #|Content-Type:text/plain
        #|
        #|{"body": "Not: a header"}
        #|HTTP/1.1 404 Not Found
      ),
    ),
    content=(
      #|1|
      #|2|[keyword POST] [link /path?q=1] [keyword HTTP/1.1]
      #|3|[property Host][punctuation :] [string example.com]
      #|4|[property X-Long][punctuation :] [string first part]
      #|5|  [string continued]
      #|6|[invalid bad header]
      #|7|[property Content-Type][punctuation :][string text/plain]
      #|8|
      #|9|{"body": "Not: a header"}
      #|10|HTTP/1.1 404 Not Found
      #|
    ),
  )
}

///|
test "responses and odd request lines" {
  inspect(
    show(
      (
        #|HTTP/2 200 OK
        #|Content-Length: 5
        #|
        #|hello
      ),
    ),
    content=(
      #|1|[keyword HTTP/2] [number 200] OK
      #|2|[property Content-Length][punctuation :] [string 5]
      #|3|
      #|4|hello
      #|
    ),
  )
  inspect(
    show(
      (
        #|GET http://example.com/ HTTP/1.0 extra
        #|: no name
      ),
    ),
    content=(
      #|1|[keyword GET] [link http://example.com/] [invalid HTTP/1.0 extra]
      #|2|[invalid : no name]
      #|
    ),
  )
  inspect(
    show("GET /index.html"),
    content=(
      #|1|[keyword GET] [link /index.html]
      #|
    ),
  )
}
