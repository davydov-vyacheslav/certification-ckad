#!/usr/bin/env bash
# Creates a kind cluster with Calico for Day 17 (NetworkPolicy) and verifies that policies are enforced.
#
# Usage:
#   ./setup-netpol.sh [create|test|delete]      (default: create)
#   CLUSTER=netpol ./setup-netpol.sh create     (cluster name; kubectl context = kind-$CLUSTER)
#
#   create  create the cluster (if missing), install Calico, wait for Ready, run the test
#   test    run only the enforcement test on an existing cluster
#   delete  delete the cluster
#
# All kubectl calls use --context; the current context is restored afterwards.
set -euo pipefail

CLUSTER="${CLUSTER:-netpol}"
CTX="kind-${CLUSTER}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTION="${1:-create}"

k() { kubectl --context "$CTX" "$@"; }

need() { command -v "$1" >/dev/null 2>&1 || { echo "missing command: $1" >&2; exit 1; }; }

cluster_exists() { kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; }

create() {
  need docker; need kind; need kubectl
  docker info >/dev/null 2>&1 || { echo "Docker is not running" >&2; exit 1; }

  local prev
  prev="$(kubectl config current-context 2>/dev/null || true)"

  if cluster_exists; then
    echo "cluster $CLUSTER already exists, skipping creation"
  else
    kind create cluster --name "$CLUSTER" --config "$DIR/kind-netpol.yaml"
  fi

  if k -n kube-system get ds calico-node >/dev/null 2>&1; then
    echo "Calico is already installed"
  else
    # create, not apply: Calico CRDs exceed the last-applied annotation size limit
    k create -f "$DIR/calico-v3.28.0.yaml"
  fi

  k -n kube-system rollout status ds/calico-node --timeout=240s
  k wait --for=condition=Ready node --all --timeout=240s
  k get nodes -o wide

  # kind switches the current context to the new cluster: restore the previous one
  if [ -n "$prev" ] && [ "$prev" != "$CTX" ]; then
    kubectl config use-context "$prev" >/dev/null
    echo "current context restored: $prev (to work with netpol: kubectl config use-context $CTX)"
  fi

  test_enforcement
}

# wget from client to web: 0 = reachable, non-zero = timeout/refused
reach() { k -n nptest exec client -- wget -q -O /dev/null -T 5 http://web 2>/dev/null; }

test_enforcement() {
  echo "== enforcement test on $CTX =="
  k delete ns nptest --ignore-not-found --wait=true >/dev/null
  k apply -f "$DIR/enforcement-test.yaml" >/dev/null
  k -n nptest wait --for=condition=Ready pod/web pod/client --timeout=120s >/dev/null

  if ! reach; then
    echo "FAIL: web is unreachable before the policy (network problem, not policy)"
    k delete ns nptest --wait=false >/dev/null
    return 1
  fi
  echo "before policy: web reachable (expected)"

  k apply -f "$DIR/enforcement-deny.yaml" >/dev/null
  local blocked=no
  for _ in 1 2 3 4 5; do
    sleep 3
    if ! reach; then blocked=yes; break; fi
  done

  k delete ns nptest --wait=false >/dev/null
  if [ "$blocked" = yes ]; then
    echo "PASS: web is unreachable after deny-ingress, NetworkPolicy is enforced"
  else
    echo "FAIL: web is still reachable after deny-ingress, NetworkPolicy is NOT enforced"
    return 1
  fi
}

case "$ACTION" in
  create) create ;;
  test)   need kubectl; test_enforcement ;;
  delete) need kind; kind delete cluster --name "$CLUSTER" ;;
  *) echo "usage: $0 [create|test|delete]" >&2; exit 2 ;;
esac
