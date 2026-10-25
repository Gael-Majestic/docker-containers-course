# 03 · Container security

**Goal:** apply least privilege to containers, and keep secrets out of images.

Run the checks: `bash modules/03-container-security/check.sh`

## Containers run as root by default

`docker run alpine id -u` prints `0`. Root inside a container is the same user ID as root on the
host, held back only by namespaces and dropped capabilities; a kernel or runtime vulnerability can
turn it into root on the host. So:

**1. Run as an unprivileged user.** Create a user with a fixed UID in the image and switch to it
with `USER` ([`Dockerfile`](Dockerfile)). Make the code read-only for that user (`COPY --chmod=0444`),
so a compromised process cannot rewrite the application.

**2. Make the root filesystem read-only** (`--read-only`, or `read_only: true` in Compose) and give the
process a `tmpfs` for scratch files. An attacker cannot drop tools or change binaries.

**3. Drop Linux capabilities.** Root's power is split into ~40 capabilities (`capabilities(7)`).
Docker keeps a default subset; `--cap-drop ALL` removes them, and you add back only what is needed
(`--cap-add NET_BIND_SERVICE` to bind ports below 1024, for example). The check shows root failing to
`chown` once `CAP_CHOWN` is gone.

**4. Forbid privilege escalation** with `--security-opt no-new-privileges`: setuid programs such as
`su` can no longer gain privileges.

Never use `--privileged` for applications: it gives the container nearly all of the host's power.

## Secrets do not belong in images

| [`Dockerfile.leaky`](secrets/Dockerfile.leaky) | [`Dockerfile.safe`](secrets/Dockerfile.safe) |
|---|---|
| `ARG API_TOKEN`, used in a `RUN` | `RUN --mount=type=secret,id=api_token` |
| the value is recorded in `docker history` | the value exists only during that step, as a file |

The check builds both with the same token and searches each image's history for it. Images are
copied to registries, laptops and CI caches; anything baked into a layer should be considered public.
At run time, pass secrets through the orchestrator's secret mechanism, not the image.

## Try it yourself

1. Scan the images from module 02 for known vulnerabilities, for example with
   `docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy image python:3.12`,
   and compare the full and slim bases.
2. Run Docker in rootless mode and check which user the container processes run as on the host.

## Official references

- Docker: [Docker security](https://docs.docker.com/engine/security/),
  [build secrets](https://docs.docker.com/build/building/secrets/),
  [rootless mode](https://docs.docker.com/engine/security/rootless/),
  [`docker run` reference](https://docs.docker.com/reference/cli/docker/container/run/)
- Linux manual, [capabilities(7)](https://man7.org/linux/man-pages/man7/capabilities.7.html)
- OWASP, [Docker Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html)
