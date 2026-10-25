#!/usr/bin/env bash
# Module 01: a container is an ordinary Linux process, isolated by namespaces and limited by cgroups.
# shellcheck source=lib/assert.sh
source "$(dirname "$0")/../../lib/assert.sh"

cleanup() { docker rm -f "$RUN_ID-sleeper" "$RUN_ID-oom" >/dev/null 2>&1 || true; }
trap cleanup EXIT

step "PID namespace: inside the container, the first process is PID 1"
# "; true" stops the shell from replacing itself with cat (exec optimisation), so sh stays PID 1.
pid1=$(docker run --rm alpine:3.20 sh -c 'cat /proc/1/comm; true')
assert_eq "$pid1" "sh" "the container's own shell is PID 1; the host's processes are invisible"
count=$(docker run --rm alpine:3.20 sh -c 'ls -d /proc/[0-9]* | wc -l; true')
assert_true "only $count processes are visible inside the container" test "$count" -le 5

step "UTS namespace: the container has its own hostname"
docker run -d --name "$RUN_ID-sleeper" --hostname lesson-01 alpine:3.20 sleep 300 >/dev/null
assert_eq "$(docker exec "$RUN_ID-sleeper" hostname)" "lesson-01" "hostname set with --hostname"
assert_true "the host's hostname is unchanged" test "$(hostname)" != "lesson-01"

step "It is a normal process on the host"
host_pid=$(docker inspect -f '{{.State.Pid}}' "$RUN_ID-sleeper")
assert_contains "$(docker top "$RUN_ID-sleeper")" "sleep 300" "docker top lists the process"
if [[ -r "/proc/$host_pid/cmdline" ]]; then
  # Readable only when Docker runs directly on this Linux host (not inside a desktop VM).
  assert_contains "$(tr '\0' ' ' <"/proc/$host_pid/cmdline")" "sleep 300" "the host sees it as PID $host_pid"
else
  pass "skipped the host /proc check (Docker runs inside a VM here)"
fi

step "cgroups: limits are files in /sys/fs/cgroup"
limits=$(docker run --rm --memory 32m --memory-swap 32m --cpus 0.5 alpine:3.20 \
  sh -c 'cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max')
assert_contains "$limits" "33554432" "--memory 32m became memory.max = 33554432 bytes"
assert_contains "$limits" "50000 100000" "--cpus 0.5 became 50 ms of CPU per 100 ms period"

step "Exceeding the memory limit gets the process killed (OOM)"
# Writing every byte matters: zero-filled memory is mapped lazily and does not count until touched.
docker run --name "$RUN_ID-oom" --memory 32m --memory-swap 32m python:3.12-alpine \
  python -c "data = b'x' * (100 * 1024 * 1024)" >/dev/null 2>&1 || true
# Docker records the OOM event asynchronously, a moment after the container exits: wait for it.
for _ in $(seq 1 10); do
  [[ "$(docker inspect -f '{{.State.OOMKilled}}' "$RUN_ID-oom")" == true ]] && break
  sleep 0.5
done
echo "   container state: $(docker inspect -f 'exit={{.State.ExitCode}} oom={{.State.OOMKilled}} error={{.State.Error}}' "$RUN_ID-oom")"
assert_eq "$(docker inspect -f '{{.State.OOMKilled}}' "$RUN_ID-oom")" "true" "the kernel's OOM killer stopped it"
assert_eq "$(docker inspect -f '{{.State.ExitCode}}' "$RUN_ID-oom")" "137" "exit code 137 = 128 + SIGKILL (9)"

printf '\nmodule 01: all checks passed\n'
