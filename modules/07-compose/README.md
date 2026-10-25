# 07 · Docker Compose

**Goal:** describe an application of several containers (services, network, volume, start-up order)
in one file you can version, review and run with one command.

Run the checks: `bash modules/07-compose/check.sh`

## The application

[`compose.yaml`](compose.yaml) runs two services:

- `web`: a visit counter ([`app/app.py`](app/app.py)) that increments a key in Redis on each request.
  It speaks Redis's wire protocol (RESP) over a plain socket, which shows how simple the protocol is;
- `redis`: the official Redis image with append-only persistence on a named volume.

Everything from the earlier modules appears in the file: a user-defined network (05), a named volume
(06), a read-only web container (04), and an image built from a Dockerfile (03).

## What Compose adds

**Service discovery.** Compose creates a network for the project; `web` reaches Redis at the host name
`redis`, the service name.

**Start-up order based on health.** `depends_on` with `condition: service_healthy` starts `web` only
after Redis's health check (`redis-cli ping`) passes. Without the condition, Compose would only wait
for the Redis *container to start*, and the first requests could fail while Redis is still loading.

**One command for the lifecycle.** `docker compose up -d --build --wait` builds, starts and waits for
every health check; `docker compose down -v` removes containers, network and volumes.

**Only what is needed is published.** Only `web` publishes a port, on `127.0.0.1`. Redis is reachable
from `web` but not from the host, which the check verifies.

The check also recreates the Redis container and confirms the counter continues: the data lives in
the volume, not in the container.

## Try it yourself

1. Remove `condition: service_healthy`, run `docker compose up` a few times and watch the first
   request.
2. Scale the web service with `docker compose up --scale web=3` (remove the fixed host port first) and
   put a reverse proxy in front.
3. Add a `profiles: [debug]` service with a Redis GUI that starts only with `--profile debug`.

## Official references

- Docker Compose: [overview](https://docs.docker.com/compose/),
  [Compose file reference](https://docs.docker.com/reference/compose-file/),
  [control start-up order](https://docs.docker.com/compose/how-tos/startup-order/),
  [networking in Compose](https://docs.docker.com/compose/how-tos/networking/)
- Redis: [persistence](https://redis.io/docs/latest/operate/oss_and_stack/management/persistence/),
  [RESP protocol specification](https://redis.io/docs/latest/develop/reference/protocol-spec/)
