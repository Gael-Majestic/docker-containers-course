#!/usr/bin/env bash
# Module 02: images are stacks of cached layers; their order decides what gets rebuilt.
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)

cleanup() {
  docker rm -f "$RUN_ID-web" >/dev/null 2>&1 || true
  docker rmi -f "$RUN_ID-naive" "$RUN_ID-good" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

# Build from a copy, so the check can change the code without touching the repository.
cp -r "$here/app" "$here/Dockerfile" "$here/Dockerfile.naive" "$work/"
build() { docker build --progress=plain -f "$work/$1" -t "$2" "$work" 2>&1; }

step "Both Dockerfiles build and the image serves requests"
build Dockerfile.naive "$RUN_ID-naive" >/dev/null
build Dockerfile "$RUN_ID-good" >/dev/null
docker run -d --name "$RUN_ID-web" -p 127.0.0.1:18002:8000 "$RUN_ID-good" >/dev/null
for _ in $(seq 1 20); do curl -fsS localhost:18002 >/dev/null 2>&1 && break; sleep 0.5; done
assert_contains "$(curl -fsS localhost:18002)" "hello from" "the multi-stage image answers HTTP"

step "Multi-stage on a slim base makes a much smaller image"
naive=$(docker image inspect -f '{{.Size}}' "$RUN_ID-naive")
good=$(docker image inspect -f '{{.Size}}' "$RUN_ID-good")
echo "   naive: $((naive / 1024 / 1024)) MiB   multi-stage: $((good / 1024 / 1024)) MiB"
[[ $((good * 3)) -lt "$naive" ]] && pass "the multi-stage image is less than a third of the naive one" \
  || fail "expected a much smaller image"

step "Layers are visible with docker history; build tools stay in the build stage"
assert_contains "$(docker history --no-trunc "$RUN_ID-naive")" "pip install" "the naive image carries its pip install layer"
good_history=$(docker history --no-trunc "$RUN_ID-good")
assert_contains "$good_history" "COPY /venv /venv" "the final image only copies the finished virtual environment"
[[ "$good_history" != *"pip install"* ]] && pass "the pip install step is not part of the final image" \
  || fail "the final image still contains the pip install layer"
docker run --rm "$RUN_ID-naive" sh -c 'command -v gcc' >/dev/null && pass "the naive image ships a C compiler (gcc)"
assert_fails "the slim multi-stage image has no compiler" docker run --rm "$RUN_ID-good" sh -c 'command -v gcc'

step "Change the code: the good Dockerfile reuses the cached dependency layer"
echo "# a code change" >>"$work/app/app.py"
good_log=$(build Dockerfile "$RUN_ID-good")
naive_log=$(build Dockerfile.naive "$RUN_ID-naive")
grep -A1 "RUN /venv/bin/pip install" <<<"$good_log" | grep -q CACHED \
  && pass "Dockerfile: pip install was CACHED" || fail "Dockerfile: pip install ran again"
if grep -A1 "RUN pip install" <<<"$naive_log" | grep -q CACHED; then
  fail "Dockerfile.naive: pip install was unexpectedly cached"
else
  pass "Dockerfile.naive: pip install ran again because the code was copied first"
fi

printf '\nmodule 02: all checks passed\n'
