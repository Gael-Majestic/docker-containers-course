# 03 · Images and layers

**Goal:** understand what an image is, why the order of Dockerfile instructions decides how fast
builds are, and how a multi-stage build makes images smaller.

Run the checks: `bash modules/03-images-and-layers/check.sh`

## An image is a stack of layers

Each filesystem-changing instruction (`RUN`, `COPY`, `ADD`) creates a read-only **layer**. A container
adds one thin writable layer on top. Layers are content-addressed (identified by the hash of their
contents), so identical layers are stored once and shared between images. `docker history <image>`
lists them.

## The build cache, and why order matters

BuildKit reuses a layer when the instruction and everything it depends on are unchanged. Once one
step changes, **every step after it is rebuilt**. So put what changes rarely first and what changes
often last:

| [`Dockerfile.naive`](Dockerfile.naive) | [`Dockerfile`](Dockerfile) |
|---|---|
| `COPY app/ .` then `RUN pip install` | copy `requirements.txt`, install, *then* copy the code |
| any code edit reinstalls all dependencies | a code edit reuses the cached dependency layer |

The check edits `app.py` and rebuilds both: the good Dockerfile reports the `pip install` step as
`CACHED`; the naive one runs it again.

## Multi-stage builds

A Dockerfile can have several `FROM` stages. Build tools live in an early stage; the final stage
copies in only what the application needs (`COPY --from=build /venv /venv`). Together with the
`-slim` base image, the check shows the result is a fraction of the size of the naive image built on
the full `python:3.12` image, which ships compilers and documentation.

Smaller images download faster, start faster, and contain fewer packages that could have
vulnerabilities (module 04).

## Try it yourself

1. Add a `.dockerignore` and see how the build context sent to the builder shrinks.
2. Replace the final stage with a distroless Python base image. What do you lose (hint: a shell)?
3. Use a cache mount (`RUN --mount=type=cache,target=/root/.cache/pip`) and compare rebuild times
   after changing `requirements.txt`.

## Official references

- Docker: [build cache](https://docs.docker.com/build/cache/),
  [multi-stage builds](https://docs.docker.com/build/building/multi-stage/),
  [building best practices](https://docs.docker.com/build/building/best-practices/),
  [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)
- Open Container Initiative, [image specification](https://github.com/opencontainers/image-spec)
