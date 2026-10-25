#!/usr/bin/env bash
# Small helpers shared by every module's check.sh.
# Each check states a claim from the lesson, runs it against the real Docker engine, and fails
# loudly if the claim does not hold.

set -euo pipefail

step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
pass() { printf '   \033[32mPASS\033[0m %s\n' "$*"; }
fail() {
  printf '   \033[31mFAIL\033[0m %s\n' "$*" >&2
  exit 1
}

# assert_contains <haystack> <needle> <description>
assert_contains() {
  if [[ "$1" == *"$2"* ]]; then pass "$3"; else fail "$3 (expected to find '$2' in: $1)"; fi
}

# assert_eq <actual> <expected> <description>
assert_eq() {
  if [[ "$1" == "$2" ]]; then pass "$3"; else fail "$3 (expected '$2', got '$1')"; fi
}

# assert_not_contains <haystack> <needle> <description>
assert_not_contains() {
  if [[ "$1" != *"$2"* ]]; then pass "$3"; else fail "$3 (did not expect to find '$2')"; fi
}

# assert_true <description> <command...>: the command must succeed
assert_true() {
  local description=$1
  shift
  if "$@" >/dev/null 2>&1; then pass "$description"; else fail "$description"; fi
}

# assert_fails <description> <command...>: the command must exit non-zero
assert_fails() {
  local description=$1
  shift
  if "$@" >/dev/null 2>&1; then fail "$description (the command succeeded)"; else pass "$description"; fi
}

# Directory of the module that sourced this file, so checks can run from anywhere.
module_dir() { cd "$(dirname "${BASH_SOURCE[1]}")" && pwd; }

# A unique prefix for every container, network and volume a check creates, so parallel runs and
# leftovers from an interrupted run never collide.
RUN_ID="course-$$"
export RUN_ID
