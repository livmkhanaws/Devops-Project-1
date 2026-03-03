# -------- Build stage --------
FROM golang:1.25-alpine AS base

WORKDIR /app

COPY go.mod ./
RUN go mod download

COPY . .
RUN go build -o main .

# -------- Runtime stage --------
FROM gcr.io/distroless/base-debian12

WORKDIR /app

COPY --from=base /app/main ./main

EXPOSE 8080
CMD ["./main"]