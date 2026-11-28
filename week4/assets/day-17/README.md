# Day 17: cluster with NetworkPolicy (kind + Calico)

Why: kindnet, the default CNI in kind, does **not** enforce NetworkPolicy. Day 17 and the weekx NetworkPolicy tasks must be done in a separate kind cluster named `netpol` that runs Calico (kubectl context `kind-netpol`).

## Files

| File | Purpose |
|---|---|
| `kind-netpol.yaml` | 1 control-plane + 1 worker, `disableDefaultCNI`, podSubnet `192.168.0.0/16`, node image `kindest/node:v1.37.0` pinned by digest |
| `calico-v3.28.0.yaml` | local copy of the Calico v3.28.0 manifest (no network or version dependency) |
| `enforcement-test.yaml` | namespace `nptest`, Pod `web` (nginx) + Service, Pod `client` (busybox) |
| `enforcement-deny.yaml` | deny-all ingress policy for `nptest` |
| `setup-netpol.sh` | create, test and delete the cluster |

## Quick path

```bash
cd week4/assets/day-17
./setup-netpol.sh create      # cluster + Calico + enforcement test (~3-5 min)
./setup-netpol.sh test        # enforcement test only, on an existing cluster (~20 s)
./setup-netpol.sh delete      # delete the cluster
CLUSTER=other-name ./setup-netpol.sh create   # different name; context becomes kind-<name>
```

The script is idempotent: it skips an existing cluster and an already installed Calico. Every `kubectl` call uses `--context kind-netpol`, and after `create` the current context is restored to the previous one.

Expected test output: `before policy: web reachable (expected)`, then `PASS: web is unreachable after deny-ingress, NetworkPolicy is enforced`. Any `FAIL` means do not start the Day 17 practice.

## Manual path (if the script is unavailable)

```bash
kind create cluster --name netpol --config kind-netpol.yaml
kubectl --context kind-netpol create -f calico-v3.28.0.yaml        # create, not apply (CRDs are too large)
kubectl --context kind-netpol -n kube-system rollout status ds/calico-node --timeout=240s
kubectl --context kind-netpol wait --for=condition=Ready node --all --timeout=240s
```

Manual test: apply `enforcement-test.yaml`, run `wget -T 5 -O- http://web` from `client` (returns HTML), apply `enforcement-deny.yaml`, repeat (times out), then delete namespace `nptest`.

## Working with two clusters

- Switch: `kubectl config use-context kind-netpol`. Switch back: `kubectl config use-context kind-ckad` (your main cluster). Use `use-context`: `set-context` only edits a context entry and does not switch.
- Check where you are: `kubectl config current-context` and `kubectl get ns` (the main cluster has `ingress-nginx`, `netpol` does not).
- Docker resources: if the machine is slow, stop the second cluster first: `docker stop netpol-control-plane netpol-worker` (start again with `docker start ...`). Delete the cluster only when you no longer need it (the weekx NetworkPolicy tasks use it).

## Third-party files

`calico-v3.28.0.yaml` is a copy of the upstream Calico v3.28.0 manifest (Apache-2.0, https://github.com/projectcalico/calico); it is kept locally so the exercise does not depend on the network or on a newer version.

## Limits

- No ingress-nginx and no metrics-server in this cluster: do not use it for Ingress or `kubectl top` topics.
- Tested end to end: `create` on a machine without an existing `netpol` cluster ends with `PASS` (versions used: kind v0.33.0, node v1.37.0, Calico v3.28.0; arm64).
