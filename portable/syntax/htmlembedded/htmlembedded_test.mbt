///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "ruby" => Some(@ruby.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String, script? : String) -> String {
  let tokenizer = @htmlembedded.mode(script?, resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "ejs" {
  inspect(
    show(
      script="javascript",
      (
        #|<ul>
        #|  <%-- a comment
        #|  over lines --%>
        #|  <% for (var i = 0; i < n; i++) { %>
        #|    <li class="<%= cls %>"><%= items[i] %></li>
        #|  <% } %>
        #|  <script>var y = "<%= value %>";</script>
        #|  <% /* open
        #|  comment */ x %>
        #|</ul>
      ),
    ),
    content=(
      #|1|[punctuation <][tag ul][punctuation >]
      #|2|  [comment <%-- a comment]
      #|3|[comment   over lines --%>]
      #|4|  <% [keyword for] [punctuation (][keyword var] [variable+declaration i] [operator =] [number 0][punctuation ;] [variable i] [operator <] [variable n][punctuation ;] [variable i][operator ++][punctuation )] [punctuation {] %>
      #|5|    [punctuation <][tag li] [attribute class][operator =][string "]<%[operator =] [variable cls] %>[string "][punctuation >]<%[operator =] [variable items][punctuation [][variable i][punctuation ]] %>[punctuation </][tag li][punctuation >]
      #|6|  <% [punctuation }] %>
      #|7|  [punctuation <][tag script][punctuation >][keyword var] [variable+declaration y] [operator =] [string "]<%[operator =] [variable value] %>[string ";][punctuation </][tag script][punctuation >]
      #|8|  <% [comment /* open]
      #|9|[comment   comment */] [variable x] %>
      #|10|[punctuation </][tag ul][punctuation >]
      #|
    ),
  )
}

///|
test "erb and plain blocks" {
  inspect(
    show(
      script="ruby",
      (
        #|<p><%= @user.name %></p>
        #|<% 3.times do |i| %>x<% end %>
      ),
    ),
    content=(
      #|1|[punctuation <][tag p][punctuation >]<%[operator =] [variable @user][punctuation .][property name] %>[punctuation </][tag p][punctuation >]
      #|2|<% [number 3][punctuation .][property times] [keyword do] [punctuation |][variable+declaration i][punctuation |] %>x<% [keyword end] %>
      #|
    ),
  )
  inspect(
    show(
      (
        #|<p><%= @user.name %></p>
        #|<%@ page language="java" %>
      ),
    ),
    content=(
      #|1|[punctuation <][tag p][punctuation >]<%= @user.name %>[punctuation </][tag p][punctuation >]
      #|2|<%@ page language="java" %>
      #|
    ),
  )
}
