#!/usr/bin/env bash
# Module 07: Compose describes a multi-container application as one versioned file.
# shellcheck source=lib/assert.sh
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)
compose() { docker compose -p "$RUN_ID" -f "$here/compose.yaml" "$@"; }

cleanup() { compose down -v --remove-orphans >/dev/null 2>&1 || true; }
trap cleanup EXIT

step "docker compose up --wait starts both services and waits for their health checks"
compose up -d --build --wait --wait-timeout 120 >/dev/null 2>&1 || {
  compose ps
  compose logs
  fail "the stack did not become healthy"
}
assert_contains "$(compose ps --format '{{.Service}} {{.Health}}')" "web healthy" "web reports healthy"
assert_contains "$(compose ps --format '{{.Service}} {{.Health}}')" "redis healthy" "redis reports healthy"

step "The web service reaches Redis by its service name"
first=$(curl -fsS localhost:18006/count)
second=$(curl -fsS localhost:18006/count)
assert_eq "$second" "$((first + 1))" "each request increments the counter stored in Redis"

step "Redis is not published: only the web port is reachable from the host"
assert_fails "port 6379 is not reachable from the host" bash -c 'exec 3<>/dev/tcp/127.0.0.1/6379'

step "Data in the named volume survives re-creating the Redis container"
compose up -d --force-recreate --wait --wait-timeout 120 redis >/dev/null 2>&1
after=$(curl -fsS localhost:18006/count)
assert_eq "$after" "$((second + 1))" "the counter continued from $second after Redis was recreated"

step "down -v removes containers, network and volume"
compose down -v >/dev/null 2>&1
assert_eq "$(docker volume ls -q --filter "name=${RUN_ID}_redis-data")" "" "the volume is gone"

printf '\nmodule 07: all checks passed\n'
