#!/usr/bin/env bash
# Module 02: what each Dockerfile instruction really does, proved one by one.
# shellcheck source=lib/assert.sh
source "$(dirname "$0")/../../lib/assert.sh"
here=$(cd "$(dirname "$0")" && pwd)
context=$(mktemp -d)
IMAGE="$RUN_ID-demo"

cleanup() {
  docker rm -f "$RUN_ID-health" >/dev/null 2>&1 || true
  docker rmi -f "$IMAGE" "$IMAGE:base" "$RUN_ID-shell" "$RUN_ID-exec" "$RUN_ID-child" >/dev/null 2>&1 || true
  rm -rf "$context"
}
trap cleanup EXIT

# Prepare a build context: the demo files, an archive for ADD/COPY, and two files .dockerignore
# must keep out of the image.
cp -r "$here/demo/." "$context/"
mkdir -p "$context/archive-src" && echo "inside the archive" >"$context/archive-src/note.txt"
tar -czf "$context/archive.tar.gz" -C "$context/archive-src" note.txt && rm -r "$context/archive-src"
echo "API_TOKEN=do-not-ship" >"$context/secret.env"
echo "scratch notes" >"$context/local-notes.txt"

step "docker build turns the Dockerfile and its context into an image"
docker build -q -t "$IMAGE" "$context" >/dev/null
docker build -q --target base -t "$IMAGE:base" "$context" >/dev/null
pass "built $IMAGE (last stage) and $IMAGE:base (--target base)"
show() { docker run --rm "$@"; }
json() { python3 -c "import json,sys; print(json.load(sys.stdin)$1)"; }

step "ENV persists into the container; ARG does not"
out=$(show "$IMAGE")
assert_eq "$(json "['APP_GREETING']" <<<"$out")" "hello from ENV" "ENV APP_GREETING is set at run time"
assert_eq "$(json "['BUILD_NOTE']" <<<"$out")" "None" "ARG BUILD_NOTE is not an environment variable at run time"
assert_contains "$(show --entrypoint cat "$IMAGE" build-note.txt)" "set at build time" \
  "...but RUN could read it during the build"
docker build -q --build-arg BUILD_NOTE=overridden -t "$IMAGE" "$context" >/dev/null
assert_contains "$(show --entrypoint cat "$IMAGE" build-note.txt)" "overridden" "--build-arg changes an ARG value"

step "WORKDIR creates the directory and makes it the current one"
assert_eq "$(json "['cwd']" <<<"$out")" "/opt/demo" "the process starts in /opt/demo"

step "USER sets who the process runs as"
assert_eq "$(json "['uid']" <<<"$out")" "10001" "the process runs as uid 10001, not root"

step "COPY --chown --chmod sets owner and permissions"
assert_eq "$(show --entrypoint stat "$IMAGE" -c '%u %a' show.py)" "10001 444" "show.py is owned by 10001 with mode 0444"

step "ADD extracts a local tar archive; COPY copies it as it is"
files=$(json "['files']" <<<"$out")
assert_contains "$files" "unpacked/note.txt" "ADD unpacked archive.tar.gz"
assert_contains "$files" "copied/archive.tar.gz" "COPY kept the archive file"

step ".dockerignore keeps files out of the build context, and therefore out of the image"
assert_contains "$files" "context/show.py" "COPY . copied the build context"
assert_not_contains "$files" "secret.env" "secret.env was never sent to the builder"
assert_not_contains "$files" "local-notes.txt" "local-notes.txt was excluded too"

step "ENTRYPOINT always runs; CMD is the default argument list, replaced by docker run arguments"
assert_eq "$(json "['argv']" <<<"$out")" "['--default-argument']" "no arguments: CMD's default is used"
assert_eq "$(show "$IMAGE" hello world | json "['argv']")" "['hello', 'world']" \
  "docker run IMAGE hello world: the arguments replace CMD and go to the ENTRYPOINT"

step "LABEL, EXPOSE and STOPSIGNAL are metadata in the image configuration"
assert_eq "$(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.title"}}' "$IMAGE:base")" \
  "dockerfile-demo" "the label is readable with docker image inspect"
assert_contains "$(docker image inspect -f '{{json .Config.ExposedPorts}}' "$IMAGE")" "8000/tcp" "port 8000 is recorded as exposed"
assert_eq "$(docker image inspect -f '{{.Config.StopSignal}}' "$IMAGE")" "SIGINT" "STOPSIGNAL is SIGINT"
docker run -d --name "$RUN_ID-health" --entrypoint sleep "$IMAGE" 60 >/dev/null
assert_eq "$(docker port "$RUN_ID-health")" "" "EXPOSE alone publishes nothing: docker port is empty"

step "HEALTHCHECK makes Docker probe the container"
for _ in $(seq 1 20); do
  [[ "$(docker inspect -f '{{.State.Health.Status}}' "$RUN_ID-health")" == healthy ]] && break
  sleep 1
done
assert_eq "$(docker inspect -f '{{.State.Health.Status}}' "$RUN_ID-health")" "healthy" "the container reports healthy"

step "Multi-stage: the later stage inherits everything; --target picks a stage"
assert_eq "$(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.title"}}' "$IMAGE")" \
  "dockerfile-demo (with-note stage)" "the final image is the last stage, with its own label"
child=$(printf 'FROM %s\n' "$IMAGE" | docker build -t "$RUN_ID-child" --progress=plain - 2>&1)
assert_contains "$child" "an image was built FROM the with-note stage" "ONBUILD ran in a child image's build"

step "Shell form runs through /bin/sh; exec form does not"
# The single quotes are deliberate: $HOME must reach the Dockerfile unexpanded.
# shellcheck disable=SC2016
{
  printf 'FROM alpine:3.20\nCMD echo "home is $HOME"\n' | docker build -q -t "$RUN_ID-shell" - >/dev/null 2>&1
  printf 'FROM alpine:3.20\nCMD ["echo", "home is $HOME"]\n' | docker build -q -t "$RUN_ID-exec" - >/dev/null
  assert_eq "$(docker run --rm "$RUN_ID-shell")" "home is /root" "shell form: the shell expanded \$HOME"
  assert_eq "$(docker run --rm "$RUN_ID-exec")" 'home is $HOME' "exec form: no shell, so \$HOME stays literal"
}

step "docker build --check reports Dockerfile mistakes without building"
report=$(docker build --check -f "$context/Dockerfile.lint-me" "$context" 2>&1 || true)
assert_contains "$report" "FromAsCasing" "keyword casing: 'FROM ... as' should be 'FROM ... AS'"
assert_contains "$report" "LegacyKeyValueFormat" "'ENV GREETING hello' should be 'ENV GREETING=hello'"
assert_contains "$report" "JSONArgsRecommended" "CMD should use the exec (JSON) form"
assert_contains "$report" "WorkdirRelativePath" "WORKDIR should be an absolute path"
assert_true "the correct Dockerfile passes the same checks" docker build --check "$context"

printf '\nmodule 02: all checks passed\n'
