# Docker Containers: a Hands-On Course

[![CI](https://github.com/Gael-Majestic/docker-containers-course/actions/workflows/ci.yml/badge.svg)](https://github.com/Gael-Majestic/docker-containers-course/actions/workflows/ci.yml)

Nine short modules that explain how containers really work and how to build and run them well.
Every module has a lesson and a **`check.sh` that proves the lesson's claims** against a real Docker
engine: that a memory limit is enforced by the kernel, that a cached layer is reused, that a build
argument leaks into the image history while a secret mount does not, that an entrypoint without
`exec` turns `docker stop` into a `SIGKILL` after the timeout. CI runs all nine on every push.

| # | Module | What the check demonstrates |
|---|---|---|
| 01 | [Containers are processes](modules/01-containers-are-processes) | PID and UTS namespaces; the container is a host process; cgroup limits as files; an OOM kill with exit code 137 |
| 02 | [Writing a Dockerfile](modules/02-writing-a-dockerfile) | every instruction explained and proved: ARG vs ENV, WORKDIR, COPY vs ADD, .dockerignore, USER, EXPOSE, ENTRYPOINT + CMD, shell vs exec form, HEALTHCHECK, multi-stage targets, `docker build --check` |
| 03 | [Images and layers](modules/03-images-and-layers) | layer order and the build cache; a multi-stage, slim image at a fraction of the size, with no compiler |
| 04 | [Container security](modules/04-container-security) | non-root users, read-only root filesystems, dropped capabilities, `no-new-privileges`; build arguments leak secrets, secret mounts do not |
| 05 | [Networking](modules/05-networking) | DNS by container name on user-defined networks; isolation between networks; publishing on loopback only |
| 06 | [Storage](modules/06-storage) | the disposable writable layer; volumes, bind mounts (and `:ro`) and tmpfs |
| 07 | [Docker Compose](modules/07-compose) | a web service and Redis with health-based start-up order, a private network and a persistent volume |
| 08 | [Signals and shutdown](modules/08-signals-and-shutdown) | why `exec` in an entrypoint decides between a graceful exit (0) and SIGKILL (137); health checks |
| 09 | [Multi-platform images](modules/09-multi-platform) | cross-compiled amd64 and arm64 images in one manifest list, pushed to a local registry; a `scratch` image under 5 MB |

## Run the course

Requires Docker Engine 24 or later with Compose v2 and Buildx, on Linux or in Docker Desktop.

```bash
git clone https://github.com/Gael-Majestic/docker-containers-course.git
cd docker-containers-course
make check            # all modules
make check-04         # one module
```

Each module's `README.md` is the lesson: the concept, what the check proves, exercises to try, and
links to the official documentation. Checks clean up every container, image, network and volume they
create.

## How the checks are written

[`lib/assert.sh`](lib/assert.sh) provides `step`, `pass`, `fail`, `assert_eq`, `assert_contains` and
`assert_fails`. Every resource a check creates is prefixed with a per-run ID and removed by an `EXIT`
trap, so checks can run in parallel and never leave anything behind. CI runs each module as its own
job, lints every script with ShellCheck, and lints the production-style Dockerfiles with Hadolint (the
deliberately bad lesson Dockerfiles are excluded).

## References

The lessons follow the official documentation, linked from each module:

- [Docker documentation](https://docs.docker.com/): Engine, Build, Compose
- [Dockerfile reference](https://docs.docker.com/reference/dockerfile/) and
  [building best practices](https://docs.docker.com/build/building/best-practices/)
- Linux manual pages: [namespaces(7)](https://man7.org/linux/man-pages/man7/namespaces.7.html),
  [cgroups(7)](https://man7.org/linux/man-pages/man7/cgroups.7.html),
  [capabilities(7)](https://man7.org/linux/man-pages/man7/capabilities.7.html),
  [signal(7)](https://man7.org/linux/man-pages/man7/signal.7.html)
- [Open Container Initiative image specification](https://github.com/opencontainers/image-spec)

## How this was built

Written with the help of Claude Code (Anthropic's AI coding assistant). I reviewed the lessons, ran
the checks, and can explain each of them.

## Licence

[MIT](LICENSE) © 2026 Kalala Gaël Kapia
