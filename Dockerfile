FROM golang:1.25 AS build

WORKDIR /src

COPY go.mod go.sum ./
RUN go mod download

COPY api ./api
COPY cmd ./cmd
COPY db ./db
COPY internal ./internal
COPY README.md ./

RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o /out/messenger ./cmd/messenger

FROM gcr.io/distroless/base-debian12

WORKDIR /
COPY --from=build /out/messenger /messenger

EXPOSE 8080 9090

ENTRYPOINT ["/messenger"]
