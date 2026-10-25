# 09 · Multi-platform images and registries

**Goal:** publish one image name that runs natively on Intel/AMD servers and on ARM (AWS Graviton,
Apple silicon, Raspberry Pi), and see how a registry stores it.

Run the checks: `bash modules/09-multi-platform/check.sh`

## One tag, several images

An image is built for one platform (operating system and CPU architecture). A **multi-platform image**
is a *manifest list* (an OCI *image index*): one tag pointing to several images, one per platform.
When you `docker pull`, the client picks the entry that matches its machine. The check pushes to a
local registry and shows both entries with `docker buildx imagetools inspect`.

## Build without emulation

Building an ARM image on an x86 machine can run every `RUN` step under QEMU emulation, which is slow.
The [`Dockerfile`](Dockerfile) avoids it with **cross-compilation**:

- `FROM --platform=$BUILDPLATFORM` runs the build stage natively on the builder;
- BuildKit fills `TARGETOS` and `TARGETARCH` for each requested platform;
- the Go compiler produces a binary for that target.

The final stage is `FROM scratch`, an empty image: a static binary needs no operating system. The
result is a few megabytes, has no shell and no package manager, and therefore gives an attacker almost
nothing to work with (module 04).

## Registries

A registry stores images by content: layers and manifests are addressed by their SHA-256 digest, and a
tag is just a name pointing to a digest. The check runs `registry:2`, the open-source registry from the
CNCF Distribution project, which speaks the same API as Docker Hub and GHCR.

Pin images by digest (`image@sha256:...`) in production: a tag can be moved to different content, a
digest cannot.

## Try it yourself

1. Add `linux/arm/v7` to `--platform` and inspect the manifest list again.
2. Remove `--platform=$BUILDPLATFORM` from the first `FROM` and time the build: the ARM stage now
   runs under emulation (this needs QEMU, for example `docker run --privileged --rm tonistiigi/binfmt --install all`).
3. Find your image's digest with `docker buildx imagetools inspect` and run it by digest.

## Official references

- Docker: [multi-platform builds](https://docs.docker.com/build/building/multi-platform/),
  [build variables (BUILDPLATFORM, TARGETPLATFORM)](https://docs.docker.com/build/building/variables/),
  [docker-container build driver](https://docs.docker.com/build/builders/drivers/docker-container/),
  [`docker buildx imagetools`](https://docs.docker.com/reference/cli/docker/buildx/imagetools/)
- Open Container Initiative, [image index specification](https://github.com/opencontainers/image-spec/blob/main/image-index.md)
- CNCF Distribution, [registry documentation](https://distribution.github.io/distribution/)
