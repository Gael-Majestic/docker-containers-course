# 05 · Networking

**Goal:** connect containers to each other by name, keep the ones that should not talk apart, and
expose only what must be reachable from outside.

Run the checks: `bash modules/05-networking/check.sh`

## Each container has its own network stack

Thanks to the network namespace (module 01), every container has its own interfaces, routing table
and `localhost`. Docker connects containers through **networks**; the default driver, `bridge`, is a
virtual switch on the host.

## Use user-defined networks

| | default `bridge` network | user-defined bridge network |
|---|---|---|
| Name resolution | none: containers only have IP addresses | Docker's embedded DNS resolves container names |
| Isolation | every container without `--network` joins it | only the containers you attach |

```bash
docker network create front
docker run -d --name web --network front nginx:1.27-alpine
docker run --rm --network front curlimages/curl http://web     # works: "web" resolves
docker run --rm curlimages/curl http://web                     # fails on the default bridge
```

A container can join several networks (`docker network connect`). A common design puts a reverse proxy
on a `front` network and on a `back` network, and the database only on `back`, so it can never be
reached from the front.

## Publishing ports

Container ports are private until published. `-p 8080:80` maps host port 8080 to container port 80
**on every host interface**. Prefer `-p 127.0.0.1:8080:80` when only the host itself needs access.
Published ports are added to the host's firewall rules by Docker and can bypass host firewall tools
such as `ufw`, so publish deliberately.

## Try it yourself

1. Inspect a network with `docker network inspect` and find each container's IP address.
2. Create a network with `--internal` and check that its containers cannot reach the internet.
3. Run two replicas with the same `--network-alias` and see DNS return both addresses.

## Official references

- Docker: [networking overview](https://docs.docker.com/engine/network/),
  [bridge network driver](https://docs.docker.com/engine/network/drivers/bridge/),
  [packet filtering and firewalls](https://docs.docker.com/engine/network/packet-filtering-firewalls/)
