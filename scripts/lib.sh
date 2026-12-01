#!/usr/bin/env bash
# Shared helpers for the lab test scripts.
set -euo pipefail

step() { echo; echo "::group::$*"; }
endstep() { echo "::endgroup::"; }
pass() { echo "PASS: $*"; }
fail() { echo "::error::FAIL: $*"; exit 1; }

# retry <attempts> <sleep-seconds> <command...>
retry() {
  local n=$1 s=$2; shift 2
  for ((i = 1; i <= n; i++)); do
    if "$@"; then return 0; fi
    sleep "$s"
  done
  return 1
}

# expect_eq <actual> <expected> <description>
expect_eq() {
  if [[ "$1" == "$2" ]]; then pass "$3 ($1)"; else fail "$3: expected '$2', got '$1'"; fi
}

# Run a one-off curl Pod inside the cluster and print its output.
# (Not `kubectl run --rm -i`: a short-lived Pod can exit before the
#  terminal attaches, and its output is lost.)
incluster_curl() {
  local name="curl-$RANDOM"
  kubectl run "$name" --restart=Never --image=curlimages/curl:8.11.1 \
    -- curl -s --max-time 5 "$@" >/dev/null
  kubectl wait --for=jsonpath='{.status.phase}'=Succeeded "pod/$name" --timeout=90s >/dev/null
  kubectl logs "$name"
  kubectl delete pod "$name" --wait=false >/dev/null
}

dump_debug() {
  echo "::group::Debug dump"
  kubectl get all -A -o wide || true
  kubectl get events -A --sort-by=.lastTimestamp | tail -40 || true
  echo "::endgroup::"
}
trap 'dump_debug' ERR
