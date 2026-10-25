# 02 · Writing a Dockerfile

**Goal:** know every Dockerfile instruction (what it does, why and when to use it, and the mistakes
people make with it) and be able to write, build and debug a good Dockerfile from scratch.

Run the checks: `bash modules/02-writing-a-dockerfile/check.sh`. The check builds
[`demo/Dockerfile`](demo/Dockerfile), which uses almost every instruction with a comment on each line,
and proves each statement in this lesson against a real Docker engine.

---

## 1. What a Dockerfile is

A Dockerfile is a text file of **instructions** that describe how to build an image: which base to
start from, which files to add, which commands to run, and how the container should start.

```dockerfile
# syntax=docker/dockerfile:1
FROM python:3.12-slim
WORKDIR /app
COPY app.py .
CMD ["python", "app.py"]
```

Each line is `INSTRUCTION arguments`. Instructions are written in upper case by convention, run from top
to bottom, and lines starting with `#` are comments.

## 2. How a build works

```bash
docker build -t myapp:1.0 .
#             ^^^^^^^^^^^ name:tag of the resulting image
#                         ^ the build context: the folder sent to the builder
```

1. **The build context** (here `.`, the current folder) is sent to the builder, BuildKit. `COPY` and
   `ADD` can only read files from the context. Files listed in **`.dockerignore`** are never sent: use it
   to keep out `.git`, local environment files, secrets and build output.
2. **The Dockerfile is parsed**, and each instruction runs in order. Instructions that change files
   (`RUN`, `COPY`, `ADD`) produce a new **layer**; the others (`ENV`, `LABEL`, `CMD`, ...) only change
   the image's configuration.
3. **The cache:** for each instruction, BuildKit checks whether it has already built that exact step
   with the same inputs (the instruction text, the files copied, the previous layer). If so, it reuses
   the result: `CACHED` in the output. The first step that changes, and **every step after it**, is
   rebuilt. Module 03 shows how to order instructions to make the cache work for you.
4. The result is an image, listed by `docker images` and run with `docker run myapp:1.0`.

Useful build options:

| Option | What it does |
|---|---|
| `-t name:tag` | name the image (repeat for several tags) |
| `-f path/Dockerfile` | use a Dockerfile with another name or location |
| `--build-arg NAME=value` | set an `ARG` |
| `--target stage` | stop at a named stage of a multi-stage build |
| `--no-cache` | ignore the cache and rebuild every step |
| `--progress=plain` | show every step's full output (useful for debugging) |
| `--platform linux/arm64` | build for another architecture (module 09) |
| `--secret id=x,src=file` | make a secret available to `RUN --mount=type=secret` (module 04) |
| `--check` | check the Dockerfile for common mistakes without building |

## 3. The instructions, one by one

### `# syntax=docker/dockerfile:1`: parser directive

Must be the first line. It selects the Dockerfile syntax version BuildKit uses; `1` means the latest
stable 1.x, so newer features (`RUN --mount`, `COPY --chmod`, heredocs) work regardless of the Docker
version installed. Optional, but recommended.

### `FROM`: the starting point

```dockerfile
FROM python:3.12-slim AS base
```

Every image starts from another image (or from `scratch`, an empty image, module 09). `AS base` names
the stage so later stages can refer to it.

- **Choose a small, maintained base:** official images (`python`, `node`, `nginx`), and `-slim` or
  `-alpine` variants when you do not need build tools. Smaller bases mean faster pulls and fewer
  packages with vulnerabilities.
- **Pin the version:** `python:3.12-slim`, not `python:latest`. `latest` changes without warning, so the
  same Dockerfile could build a different image tomorrow. For full reproducibility, pin the digest too:
  `python:3.12-slim@sha256:...`.
- **Several `FROM` lines make a multi-stage build** (module 03): build in one stage, copy only the
  result into a small final stage.

### `ARG`: build-time variables

```dockerfile
ARG PYTHON_VERSION=3.12          # before FROM: usable in the FROM line
FROM python:${PYTHON_VERSION}-slim
ARG BUILD_NOTE="default"          # after FROM: usable in this stage
RUN echo "$BUILD_NOTE"
```

- Set at build time with `--build-arg BUILD_NOTE=...`; the default is used otherwise.
- **They exist only during the build**: the check shows `BUILD_NOTE` is `None` inside the container.
- An `ARG` declared before `FROM` must be declared again (without a value) to be used inside the stage.
- **Never pass secrets as build arguments:** their values are stored in the image history (module 04).

### `ENV`: environment variables

```dockerfile
ENV APP_GREETING="hello from ENV" \
    PYTHONUNBUFFERED=1
```

Sets variables for every later instruction **and for the running container**. Use it for configuration
defaults, `PATH` changes, and language settings such as `PYTHONUNBUFFERED=1` (print logs immediately).
Values can be overridden at run time with `docker run -e NAME=value`. Use the `NAME=value` form; the old
`ENV NAME value` form is flagged by `--check`.

### `LABEL`: metadata

```dockerfile
LABEL org.opencontainers.image.title="myapp" \
      org.opencontainers.image.source="https://github.com/you/myapp"
```

Adds key-value metadata (no files, no layer). Use the standard `org.opencontainers.image.*` keys so
registries and scanners can display them. Read with `docker image inspect`.

### `WORKDIR`: the working directory

```dockerfile
WORKDIR /opt/demo
```

Sets the directory for later `RUN`, `COPY`, `ADD`, `CMD` and `ENTRYPOINT`, and **creates it** if needed.
Always use an absolute path. Do not write `RUN cd /somewhere`: each `RUN` starts a new shell, so the `cd`
is forgotten at the next instruction.

### `RUN`: execute a command at build time

```dockerfile
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl \
 && rm -rf /var/lib/apt/lists/*
```

Runs a command **while building** and saves the changed files as a layer. This is where you install
packages, create users and compile code.

- **Chain related commands with `&&`** in one `RUN`: `apt-get update` and `apt-get install` must be in
  the same layer, otherwise a cached old `update` layer is combined with a new `install`. Clean up
  caches **in the same `RUN`**; deleting them in a later `RUN` does not make the image smaller, because
  the earlier layer still contains them.
- `--no-install-recommends` installs only what you asked for.
- With `\` you can split a long command over several lines.
- Advanced forms: `RUN --mount=type=cache,target=/root/.cache/pip pip install ...` keeps a package
  cache between builds; `RUN --mount=type=secret,id=token ...` uses a secret without storing it
  (module 04).

### `COPY`: add files from the build context

```dockerfile
COPY requirements.txt .
COPY --chown=10001:10001 --chmod=0444 show.py ./
COPY --from=build /venv /venv
```

Copies files or folders from the context into the image.

- `--chown` sets the owner and `--chmod` the permissions in the same step (no extra `RUN chmod` layer).
- `--from=stage` copies from another build stage (or another image), which is the heart of multi-stage
  builds.
- `COPY . .` copies the whole context, so a good `.dockerignore` matters; the check proves that ignored
  files never arrive.
- Copy what changes rarely (dependency lists) before what changes often (source code), so the cache is
  reused (module 03).

### `ADD`: copy with extras

```dockerfile
ADD archive.tar.gz ./unpacked/
```

Like `COPY`, but it also **extracts local tar archives** and can **download URLs**. The check shows
`ADD` unpacked the archive while `COPY` kept it as a file. Because this behaviour can surprise, **prefer
`COPY`** and use `ADD` only when you want extraction.

### `USER`: who runs the process

```dockerfile
RUN useradd --system --uid 10001 app
USER 10001:10001
```

Sets the user for later `RUN` instructions and for the container's main process. Without it, containers
run as root (module 04). Use a fixed numeric UID so file ownership and Kubernetes `runAsNonRoot` checks
work predictably. Place `USER` after the steps that need root (installing packages).

### `EXPOSE`: document the port

```dockerfile
EXPOSE 8000
```

Records which port the application listens on. **It does not publish the port**; the check shows
`docker port` is empty. Publishing happens at run time with `docker run -p 8000:8000` (module 05), or
`-P` to publish every exposed port to a random host port.

### `VOLUME`: declare data directories

```dockerfile
VOLUME ["/data"]
```

Marks a directory as holding persistent data: Docker mounts an anonymous volume there if you do not
mount one yourself. Useful for databases. Two cautions: with the legacy builder, changes made to that
directory by later `RUN` instructions are discarded (BuildKit keeps them, so the behaviour depends on the
builder), and unnamed volumes pile up on the host. Many teams therefore mount named volumes explicitly at
run time instead (module 06).

### `ENTRYPOINT` and `CMD`: how the container starts

```dockerfile
ENTRYPOINT ["python", "show.py"]
CMD ["--default-argument"]
```

- **`ENTRYPOINT`** is the program that always runs.
- **`CMD`** gives default arguments to the entrypoint, or the default command when there is no
  entrypoint.
- Arguments after the image name in `docker run IMAGE arg1 arg2` **replace `CMD`** and are passed to the
  entrypoint. The check proves both cases.

| Dockerfile | `docker run image` runs | `docker run image x y` runs |
|---|---|---|
| `CMD ["python", "app.py"]` | `python app.py` | `x y` |
| `ENTRYPOINT ["python", "app.py"]` | `python app.py` | `python app.py x y` |
| `ENTRYPOINT ["python", "app.py"]` + `CMD ["--port", "80"]` | `python app.py --port 80` | `python app.py x y` |

Override the entrypoint itself with `docker run --entrypoint sh image`, which is the standard way to get a
shell in an image to debug it.

### Shell form and exec form

Instructions that run commands (`RUN`, `CMD`, `ENTRYPOINT`) have two forms:

| | Exec form `["prog", "arg"]` | Shell form `prog arg` |
|---|---|---|
| Runs | the program directly | `/bin/sh -c "prog arg"` |
| `$VARIABLES` expanded | no (passed literally) | yes, by the shell |
| `&&`, pipes, redirects | no | yes |
| Program is PID 1 and gets signals | yes | no, the shell is (module 08) |

The check builds the same `CMD` both ways: the shell form prints `home is /root`, the exec form prints
`home is $HOME` literally. **Use exec form for `CMD` and `ENTRYPOINT`** (so the application receives
stop signals) and shell form for `RUN` when you need shell features.

### `HEALTHCHECK`: tell Docker how to test the app

```dockerfile
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
  CMD ["curl", "-fsS", "http://localhost:8000/healthz"]
```

Docker runs the command periodically; exit code 0 means healthy. The container's status becomes
`starting`, `healthy` or `unhealthy`, which Compose uses for start-up order (module 07). The command
must exist in the image (`curl` is not in every base image; module 08 uses Python instead).

### `STOPSIGNAL`: how to ask the app to stop

```dockerfile
STOPSIGNAL SIGINT
```

The signal `docker stop` sends first (default `SIGTERM`). Change it only if the application expects a
different signal to shut down gracefully.

### `SHELL`: change the shell used by shell form

```dockerfile
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
```

Makes shell-form `RUN` use bash with `pipefail`, so a failing command in a pipe fails the build. Also
used on Windows images to switch to PowerShell.

### `ONBUILD`: instructions for child images

```dockerfile
ONBUILD RUN echo "runs when another image is built FROM this one"
```

Registers an instruction that runs later, in the build of an image whose `FROM` is this image. The check
builds such a child. It hides behaviour from whoever writes the child Dockerfile, so it is rarely a good
idea.

## 4. Building a Dockerfile step by step

A method that works for any application:

1. **Start from the right base** for the language, pinned to a version: `FROM python:3.12-slim`.
2. **Set a working directory:** `WORKDIR /app`.
3. **Install dependencies first:** copy only the dependency list (`requirements.txt`,
   `package.json` and its lock file, `go.mod`) and install. This layer stays cached until the
   dependencies change.
4. **Copy the source code**, the part that changes most often.
5. **Build or compile** if the language needs it (in a separate build stage if the tools are large).
6. **Create and switch to a non-root user.**
7. **Document the port** with `EXPOSE`, add a `HEALTHCHECK`.
8. **Define how it starts** with `ENTRYPOINT`/`CMD` in exec form.
9. **Add a `.dockerignore`.**
10. **Build, run and inspect:** `docker build -t app .`, `docker run --rm app`,
    `docker history app`, `docker image inspect app`. Then check it with `docker build --check .`.

## 5. Debugging a build

- `docker build --progress=plain --no-cache .` shows each step's full output.
- Build only up to a stage with `--target`, then explore it:
  `docker run --rm -it --entrypoint sh image`.
- Check what is inside: `docker run --rm --entrypoint ls image -la /app`.
- `docker history --no-trunc image` lists the layers and the instruction that created each.
- `docker build --check .` runs BuildKit's built-in checks. The check in this module lints
  [`demo/Dockerfile.lint-me`](demo/Dockerfile.lint-me) and gets four warnings, each a common habit to
  unlearn:

| Rule | Problem | Correct form |
|---|---|---|
| `FromAsCasing` | `FROM alpine as build` mixes cases | `FROM alpine AS build` |
| `LegacyKeyValueFormat` | `ENV GREETING hello` | `ENV GREETING=hello` |
| `WorkdirRelativePath` | `WORKDIR app` depends on the previous directory | `WORKDIR /app` |
| `JSONArgsRecommended` | `CMD echo ...` in shell form | `CMD ["echo", "..."]` |

For deeper linting, [Hadolint](https://github.com/hadolint/hadolint) checks Dockerfiles and the shell
commands inside them; this course runs it in CI.

## 6. Checklist for a good Dockerfile

- [ ] Base image is official, small and pinned to a version (or digest).
- [ ] Dependencies are installed before the source code is copied (cache-friendly order).
- [ ] Package caches are removed in the same `RUN` that created them.
- [ ] Build tools stay in a build stage; the final stage holds only what runs (module 03).
- [ ] The process runs as a non-root user with a fixed UID (module 04).
- [ ] No secrets in `ARG`, `ENV` or copied files; `.dockerignore` excludes them (module 04).
- [ ] `CMD`/`ENTRYPOINT` use exec form, and the application handles `SIGTERM` (module 08).
- [ ] A `HEALTHCHECK` probes something meaningful.
- [ ] `docker build --check .` and Hadolint report nothing.

## Try it yourself

1. Write a Dockerfile for a small Node.js or Python web app using the ten steps above, then compare it
   with [`../03-images-and-layers/Dockerfile`](../03-images-and-layers/Dockerfile).
2. Swap the order of `COPY requirements.txt` and `COPY . .` and rebuild after editing a source file:
   which steps are cached now?
3. Remove `USER 10001:10001` from the demo and rerun the check: which assertion fails?

## Official references

- Docker: [Dockerfile reference](https://docs.docker.com/reference/dockerfile/),
  [writing a Dockerfile](https://docs.docker.com/get-started/docker-concepts/building-images/writing-a-dockerfile/),
  [building best practices](https://docs.docker.com/build/building/best-practices/),
  [build context and .dockerignore](https://docs.docker.com/build/concepts/context/),
  [build checks](https://docs.docker.com/build/checks/),
  [`docker build` reference](https://docs.docker.com/reference/cli/docker/buildx/build/)
- Open Container Initiative, [pre-defined annotation keys](https://github.com/opencontainers/image-spec/blob/main/annotations.md)
- [Hadolint](https://github.com/hadolint/hadolint)
