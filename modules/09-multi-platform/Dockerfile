# syntax=docker/dockerfile:1
# Cross-compilation: the build stage always runs on the builder's own platform (BUILDPLATFORM)
# and tells the Go compiler which platform to produce (TARGETOS/TARGETARCH). No emulation is
# needed, so building for ARM on an x86 machine is as fast as a native build.
FROM --platform=$BUILDPLATFORM golang:1.23-alpine AS build
ARG TARGETOS
ARG TARGETARCH
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /hello main.go

# A static binary needs no operating system at all: the final image is empty except for it.
FROM scratch
COPY --from=build /hello /hello
USER 65534:65534
ENTRYPOINT ["/hello"]
