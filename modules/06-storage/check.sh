#!/usr/bin/env bash
# Module 06: the container's writable layer is temporary; volumes, bind mounts and tmpfs are not alike.
# shellcheck source=lib/assert.sh
source "$(dirname "$0")/../../lib/assert.sh"

VOLUME="$RUN_ID-data"
host_dir=$(mktemp -d)

cleanup() {
  docker rm -f "$RUN_ID-writer" >/dev/null 2>&1 || true
  docker volume rm "$VOLUME" >/dev/null 2>&1 || true
  # Files written by root in the container belong to root on the host; remove them from a container.
  docker run --rm -v "$host_dir:/clean" alpine:3.20 sh -c 'rm -rf /clean/*' >/dev/null 2>&1 || true
  rm -rf "$host_dir"
}
trap cleanup EXIT

step "The writable layer belongs to one container and disappears with it"
docker run --name "$RUN_ID-writer" alpine:3.20 sh -c 'echo hello > /note.txt'
assert_contains "$(docker diff "$RUN_ID-writer")" "A /note.txt" "docker diff shows the file added to the writable layer"
docker rm "$RUN_ID-writer" >/dev/null
assert_fails "a new container from the same image does not have the file" docker run --rm alpine:3.20 cat /note.txt

step "A named volume outlives its containers"
docker volume create "$VOLUME" >/dev/null
docker run --rm -v "$VOLUME:/data" alpine:3.20 sh -c 'echo persisted > /data/state.txt'
assert_eq "$(docker run --rm -v "$VOLUME:/data" alpine:3.20 cat /data/state.txt)" "persisted" \
  "a second container reads what the first one wrote"

step "A bind mount shares a host directory"
echo "from the host" >"$host_dir/input.txt"
assert_eq "$(docker run --rm -v "$host_dir:/work" alpine:3.20 cat /work/input.txt)" "from the host" \
  "the container sees the host's file"
docker run --rm -v "$host_dir:/work" alpine:3.20 sh -c 'echo "from the container" > /work/output.txt'
assert_eq "$(cat "$host_dir/output.txt")" "from the container" "the host sees what the container wrote"
assert_fails "a read-only bind mount (:ro) refuses writes" \
  docker run --rm -v "$host_dir:/work:ro" alpine:3.20 touch /work/nope

step "A tmpfs mount lives in memory and is never written to disk"
assert_contains "$(docker run --rm --tmpfs /scratch:size=16m alpine:3.20 df -h /scratch)" "tmpfs" \
  "/scratch is a tmpfs, limited to 16 MiB"

printf '\nmodule 06: all checks passed\n'
