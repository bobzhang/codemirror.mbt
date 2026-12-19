///|
fn show(source : String) -> String {
  @syntax.render(source, @dockerfile.mode().tokenizer().tokenize(source)[:])
}

///|
test "instructions and their arguments" {
  inspect(
    show(
      (
        #|# syntax=docker/dockerfile:1
        #|FROM node:20-alpine AS build
        #|ARG VERSION
        #|ENV NODE_ENV=production \
        #|    # dropped comment
        #|    PORT=8080
        #|COPY --chown=node:node package*.json ./
        #|RUN echo "v=${VERSION} \"q\"" && \
        #|    npm run build
        #|CMD ["npm", "start"]
        #|ENTRYPOINT ["sh", "-c", "echo $PORT"]
        #|EXPOSE 8080/tcp 9000
        #|LABEL maintainer="someone" version="$VERSION"
        #|onbuild run echo $HOME
      ),
    ),
    content=(
      #|1|[comment # syntax=docker/dockerfile:1]
      #|2|[keyword FROM] node:20-alpine [keyword AS] [variable+declaration build]
      #|3|[keyword ARG] [variable+declaration VERSION]
      #|4|[keyword ENV] [variable+declaration NODE_ENV][operator =]production [escape \]
      #|5|    [comment # dropped comment]
      #|6|    [variable+declaration PORT][operator =]8080
      #|7|[keyword COPY] [attribute --chown][operator =]node:node package*.json ./
      #|8|[keyword RUN] echo [string "v=][variable ${VERSION}][string  ][escape \"][string q][escape \"][string "] && [escape \]
      #|9|    npm run build
      #|10|[keyword CMD] [punctuation [][string "npm"][punctuation ,] [string "start"][punctuation ]]
      #|11|[keyword ENTRYPOINT] [punctuation [][string "sh"][punctuation ,] [string "-c"][punctuation ,] [string "echo $PORT"][punctuation ]]
      #|12|[keyword EXPOSE] [number 8080]/tcp [number 9000]
      #|13|[keyword LABEL] [property maintainer][operator =][string "someone"] [property version][operator =][string "][variable $VERSION][string "]
      #|14|[keyword onbuild] [keyword run] echo [variable $HOME]
      #|
    ),
  )
}

///|
test "a string ending in an escaped backslash does not abort" {
  inspect(
    show(
      (
        #|RUN echo "a\\
        #|RUN "${\
      ),
    ),
    content=(
      #|1|[keyword RUN] echo [string "a][escape \\]
      #|2|[keyword RUN] [string "][variable ${\]
      #|
    ),
  )
}

///|
test "the JSON form continues across lines" {
  inspect(
    show(
      (
        #|CMD [ \
        #|  "sh", "-c", "echo $PORT" \
        #|]
      ),
    ),
    content=(
      #|1|[keyword CMD] [punctuation [] [escape \]
      #|2|  [string "sh"][punctuation ,] [string "-c"][punctuation ,] [string "echo $PORT"] [escape \]
      #|3|[punctuation ]]
      #|
    ),
  )
}
