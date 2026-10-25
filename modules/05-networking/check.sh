#!/usr/bin/env bash
# Module 05: user-defined networks give containers DNS by name and isolate them from each other.
# shellcheck source=lib/assert.sh
source "$(dirname "$0")/../../lib/assert.sh"

NET_A="$RUN_ID-front"
NET_B="$RUN_ID-back"
WEB="$RUN_ID-web"
CURL=curlimages/curl:8.10.1

cleanup() {
  docker rm -f "$WEB" "$RUN_ID-published" >/dev/null 2>&1 || true
  docker network rm "$NET_A" "$NET_B" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker network create "$NET_A" >/dev/null
docker network create "$NET_B" >/dev/null
docker run -d --name "$WEB" --network "$NET_A" nginx:1.27-alpine >/dev/null
for _ in $(seq 1 20); do
  docker run --rm --network "$NET_A" "$CURL" -fsS "http://$WEB" >/dev/null 2>&1 && break
  sleep 0.5
done

step "Containers on the same user-defined network find each other by name"
assert_contains "$(docker run --rm --network "$NET_A" "$CURL" -fsS "http://$WEB")" "Welcome to nginx" \
  "a container on $NET_A reaches '$WEB' by name (Docker's embedded DNS)"

step "Different networks are isolated"
assert_fails "a container on another network cannot reach it" \
  docker run --rm --network "$NET_B" "$CURL" -fsS --max-time 5 "http://$WEB"
assert_fails "the default bridge network has no name resolution between containers" \
  docker run --rm "$CURL" -fsS --max-time 5 "http://$WEB"

step "Connecting a container to a second network makes it reachable there"
docker network connect "$NET_B" "$WEB"
assert_contains "$(docker run --rm --network "$NET_B" "$CURL" -fsS --max-time 5 "http://$WEB")" "Welcome to nginx" \
  "after 'docker network connect', $NET_B reaches it too"

step "Publishing a port maps a host port to the container"
assert_fails "an unpublished container port is not reachable from the host" curl -fsS --max-time 3 localhost:18004
docker run -d --name "$RUN_ID-published" -p 127.0.0.1:18004:80 nginx:1.27-alpine >/dev/null
for _ in $(seq 1 20); do curl -fsS localhost:18004 >/dev/null 2>&1 && break; sleep 0.5; done
assert_contains "$(curl -fsS localhost:18004)" "Welcome to nginx" "-p 127.0.0.1:18004:80 publishes it on the host's loopback only"
assert_contains "$(docker port "$RUN_ID-published")" "127.0.0.1:18004" "docker port shows the mapping"

printf '\nmodule 05: all checks passed\n'
