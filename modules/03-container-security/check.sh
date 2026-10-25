#!/usr/bin/env bash
# Module 03: least privilege for containers, and keeping secrets out of images.
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)

cleanup() { docker rmi -f "$RUN_ID-app" "$RUN_ID-leaky" "$RUN_ID-safe" >/dev/null 2>&1 || true; }
trap cleanup EXIT

step "Images run as root unless told otherwise"
assert_eq "$(docker run --rm alpine:3.20 id -u)" "0" "alpine runs as root (uid 0) by default"

step "USER in the Dockerfile: the hardened image runs as uid 10001"
docker build -q -t "$RUN_ID-app" "$here" >/dev/null
assert_contains "$(docker run --rm "$RUN_ID-app")" "uid=10001" "the process runs as an unprivileged user"
assert_fails "the unprivileged user cannot modify the application code" \
  docker run --rm "$RUN_ID-app" sh -c 'echo x >> /app/hello.py'

step "--read-only: the root filesystem cannot be changed; a tmpfs gives scratch space"
assert_fails "writing to / fails with --read-only" docker run --rm --read-only alpine:3.20 touch /evil
docker run --rm --read-only --tmpfs /tmp alpine:3.20 touch /tmp/ok \
  && pass "writing to a tmpfs mount still works"

step "Capabilities: even root is limited once capabilities are dropped"
docker run --rm alpine:3.20 sh -c 'touch /f && chown nobody /f' && pass "root can chown with default capabilities"
assert_fails "with --cap-drop ALL, root cannot chown (CAP_CHOWN is gone)" \
  docker run --rm --cap-drop ALL alpine:3.20 sh -c 'touch /f && chown nobody /f'
nnp() { docker run --rm "$@" alpine:3.20 awk '/NoNewPrivs/ {print $2}' /proc/self/status; }
assert_eq "$(nnp)" "0" "by default a setuid program could still gain privileges (NoNewPrivs = 0)"
assert_eq "$(nnp --security-opt no-new-privileges)" "1" "with no-new-privileges the kernel forbids it (NoNewPrivs = 1)"

step "Secrets: build arguments leak into the image history; secret mounts do not"
token="tok-$(date +%s)-${RANDOM}"
docker build -q --build-arg "API_TOKEN=$token" -t "$RUN_ID-leaky" \
  -f "$here/secrets/Dockerfile.leaky" "$here/secrets" >/dev/null 2>&1
assert_contains "$(docker history --no-trunc "$RUN_ID-leaky")" "$token" \
  "the ARG token is readable by anyone with the image"
API_TOKEN=$token docker build -q --secret id=api_token,env=API_TOKEN -t "$RUN_ID-safe" \
  -f "$here/secrets/Dockerfile.safe" "$here/secrets" >/dev/null
safe_history=$(docker history --no-trunc "$RUN_ID-safe")
[[ "$safe_history" != *"$token"* ]] && pass "the secret mount leaves no trace in the history" \
  || fail "the token leaked into the safe image"
assert_fails "the secret is not in the image filesystem" docker run --rm "$RUN_ID-safe" cat /run/secrets/api_token

printf '\nmodule 03: all checks passed\n'
