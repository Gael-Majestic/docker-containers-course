#!/usr/bin/env bash
# Module 07: docker stop sends SIGTERM to PID 1; whether the app hears it decides between a
# graceful shutdown and a SIGKILL after the timeout.
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)
TIMEOUT=5

cleanup() {
  docker rm -f "$RUN_ID-broken" "$RUN_ID-fixed" >/dev/null 2>&1 || true
  docker rmi -f "$RUN_ID-broken" "$RUN_ID-fixed" >/dev/null 2>&1 || true
}
trap cleanup EXIT

for variant in broken fixed; do
  docker build -q --build-arg "ENTRYPOINT_SCRIPT=entrypoint-$variant.sh" -t "$RUN_ID-$variant" "$here/app" >/dev/null
  docker run -d --name "$RUN_ID-$variant" "$RUN_ID-$variant" >/dev/null
done

step "HEALTHCHECK: Docker probes the containers until they report healthy"
for variant in broken fixed; do
  for _ in $(seq 1 30); do
    [[ "$(docker inspect -f '{{.State.Health.Status}}' "$RUN_ID-$variant")" == healthy ]] && break
    sleep 1
  done
  assert_eq "$(docker inspect -f '{{.State.Health.Status}}' "$RUN_ID-$variant")" "healthy" "$variant is healthy"
done

step "Who is PID 1?"
pid1() { docker exec "$1" sh -c "tr '\0' ' ' < /proc/1/cmdline"; }
assert_contains "$(pid1 "$RUN_ID-broken")" "/bin/sh /app/entrypoint.sh" "broken: the shell running the script is PID 1"
assert_contains "$(pid1 "$RUN_ID-fixed")" "python /app/server.py" "fixed: exec made Python PID 1"

stop_seconds() {
  local start end
  start=$(date +%s.%N)
  docker stop -t "$TIMEOUT" "$1" >/dev/null
  end=$(date +%s.%N)
  awk -v a="$start" -v b="$end" 'BEGIN { printf "%.2f", b - a }'
}

step "docker stop on the broken entrypoint: SIGTERM is lost, SIGKILL after ${TIMEOUT}s"
took=$(stop_seconds "$RUN_ID-broken")
echo "   stopped after ${took}s"
awk -v t="$took" -v limit="$TIMEOUT" 'BEGIN { exit !(t >= limit) }' && pass "it waited the full ${TIMEOUT}s timeout" || fail "it stopped early"
assert_eq "$(docker inspect -f '{{.State.ExitCode}}' "$RUN_ID-broken")" "137" "exit code 137: killed by SIGKILL"
[[ "$(docker logs "$RUN_ID-broken" 2>&1)" != *"graceful shutdown"* ]] && pass "the server never saw SIGTERM" \
  || fail "the server unexpectedly received SIGTERM"

step "docker stop on the fixed entrypoint: graceful shutdown in well under a second"
took=$(stop_seconds "$RUN_ID-fixed")
echo "   stopped after ${took}s"
awk -v t="$took" 'BEGIN { exit !(t < 2) }' && pass "it stopped quickly" || fail "it took ${took}s"
assert_eq "$(docker inspect -f '{{.State.ExitCode}}' "$RUN_ID-fixed")" "0" "exit code 0: a clean exit"
assert_contains "$(docker logs "$RUN_ID-fixed" 2>&1)" "SIGTERM received: graceful shutdown" "the server handled SIGTERM"

printf '\nmodule 07: all checks passed\n'
