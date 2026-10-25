# 08 · Signals, health checks and graceful shutdown

**Goal:** make containers stop cleanly and report their health, two things orchestrators rely on for
every deployment.

Run the checks: `bash modules/08-signals-and-shutdown/check.sh`

## How a container is stopped

`docker stop` (and Kubernetes, Compose, ECS) sends **SIGTERM to PID 1** in the container, waits for a
grace period (10 seconds by default, `-t` to change it), then sends **SIGKILL**, which cannot be caught.
A well-behaved server catches SIGTERM, stops accepting new work, finishes what is in flight and exits.
A server that is SIGKILLed drops in-flight requests and may leave half-written data.

## The entrypoint trap

The [same image](app/Dockerfile) is built with two entrypoint scripts that differ by one word:

| [`entrypoint-broken.sh`](app/entrypoint-broken.sh) | [`entrypoint-fixed.sh`](app/entrypoint-fixed.sh) |
|---|---|
| `python /app/server.py` | `exec python /app/server.py` |
| the shell stays PID 1; Python is its child | `exec` replaces the shell: Python is PID 1 |
| SIGTERM goes to the shell, which does not forward it | Python's SIGTERM handler runs |
| `docker stop -t 5` takes 5 s, exit code **137** | stops in a fraction of a second, exit code **0** |

The check measures both, reads `/proc/1/comm` to show who is PID 1, and searches the logs for the
"graceful shutdown" line.

Related rules:

- Write `CMD` and `ENTRYPOINT` in **exec form** (`["python", "app.py"]`). The shell form
  (`CMD python app.py`) wraps the command in `/bin/sh -c`, which can cause the same problem.
- PID 1 is special: the kernel does not apply default signal actions to it, so a process that installs
  no handler simply ignores SIGTERM. Handle the signal explicitly.
- When PID 1 starts child processes, it must also reap them. `docker run --init` adds a tiny init
  process (tini) that forwards signals and reaps zombies.

## Health checks

`HEALTHCHECK` tells Docker how to test the application from inside the container. Docker runs it
periodically and reports `starting`, `healthy` or `unhealthy`; Compose uses it for start-up order
(module 07). Probe something meaningful (an HTTP endpoint), not merely that the process exists.

## Try it yourself

1. Remove the `signal.signal(...)` line from `server.py`, rebuild the fixed variant, and time
   `docker stop` again. Why does it now wait for the timeout even though Python is PID 1?
2. Run the broken variant with `docker run --init` and compare.

## Official references

- Docker: [`docker container stop`](https://docs.docker.com/reference/cli/docker/container/stop/),
  [ENTRYPOINT](https://docs.docker.com/reference/dockerfile/#entrypoint) and
  [shell and exec form](https://docs.docker.com/reference/dockerfile/#shell-and-exec-form),
  [HEALTHCHECK](https://docs.docker.com/reference/dockerfile/#healthcheck),
  [`--init`](https://docs.docker.com/reference/cli/docker/container/run/#init)
- Linux manual, [signal(7)](https://man7.org/linux/man-pages/man7/signal.7.html)
- Python documentation, [`signal`](https://docs.python.org/3/library/signal.html)
