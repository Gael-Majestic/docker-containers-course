#!/usr/bin/env bash
# Module 08: one image name, several platforms; registries store a manifest list per tag.
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)
PORT=15008
REGISTRY="localhost:$PORT"
IMAGE="$REGISTRY/hello:1.0.0"
BUILDER="$RUN_ID-builder"

cleanup() {
  docker buildx rm "$BUILDER" >/dev/null 2>&1 || true
  docker rm -f "$RUN_ID-registry" >/dev/null 2>&1 || true
  docker rmi -f "$IMAGE" >/dev/null 2>&1 || true
}
trap cleanup EXIT

step "Start a local registry (the same software as Docker Hub's open-source distribution)"
docker run -d --name "$RUN_ID-registry" -p "127.0.0.1:$PORT:5000" registry:2.8.3 >/dev/null
for _ in $(seq 1 20); do curl -fsS "http://$REGISTRY/v2/" >/dev/null 2>&1 && break; sleep 0.5; done
curl -fsS "http://$REGISTRY/v2/" >/dev/null && pass "the registry answers the Registry API at /v2/"

step "Build for linux/amd64 and linux/arm64 in one command, and push"
# The default builder cannot produce multi-platform images; a docker-container builder can.
# host networking lets it reach the registry on localhost.
docker buildx create --name "$BUILDER" --driver docker-container --driver-opt network=host >/dev/null
docker buildx build --builder "$BUILDER" --platform linux/amd64,linux/arm64 \
  -t "$IMAGE" --push "$here" >/dev/null 2>&1 || fail "the multi-platform build failed"
pass "built and pushed $IMAGE"

step "The tag points to a manifest list with one image per platform"
manifest=$(docker buildx imagetools inspect "$IMAGE")
assert_contains "$manifest" "linux/amd64" "an amd64 image is in the list"
assert_contains "$manifest" "linux/arm64" "an arm64 image is in the list"

step "Pulling picks the image that matches the machine"
native=$(docker run --rm "$IMAGE")
assert_contains "$native" "hello from linux/$(docker version -f '{{.Server.Arch}}')" "docker run chose the native image: $native"

step "The scratch-based image contains only the binary"
size=$(docker image inspect -f '{{.Size}}' "$IMAGE")
echo "   image size: $((size / 1024)) KiB"
[[ "$size" -lt 5000000 ]] && pass "under 5 MB: no shell, no package manager, no OS files" || fail "image is $size bytes"
assert_fails "there is no shell to exec into" docker run --rm --entrypoint sh "$IMAGE" -c true

printf '\nmodule 08: all checks passed\n'
