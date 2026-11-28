# Initial Environment Setup & Local Cluster — Practice

> Theory and setup steps live in [README.md](README.md), read that first. Attempt each task before asking the mentor for a solution; type, don't paste.
>

---

## 🟢 E1 — Shell setup works (5 min)
In a fresh shell, check that `k` is an alias for `kubectl`, TAB completes both `kubectl` and `k` (resources and verbs), and that `$do` and `$now` are defined.

**Verify:** `type k` shows the alias; `k get no<TAB>` completes to `nodes`; `echo $do` → `--dry-run=client -o yaml`; `echo $now` → `--force --grace-period=0`.

## 🟢 E2 — Cluster and add-ons are healthy (5 min)
Confirm the `ckad` cluster is the current context and that ingress, metrics and storage work.

**Verify:** `k config current-context` → `kind-ckad`; `k get nodes` → 1 control-plane + 1 worker, `Ready`; `k -n ingress-nginx get pods` → controller `Running`; `k top nodes` prints numbers; `k get sc` lists `standard`.

## 🟢 E3 — Reflexes 0–2: namespace and manifest generation (6 min)
Create namespace `dev` and make it the default for the current context. Without creating anything in the cluster, generate `pod.yaml` for a pod `nginx` and `deploy.yaml` for a Deployment `web` (3 replicas), both with image `nginx`. Then apply both.

**Verify:** `k config view --minify | grep namespace` → `dev`; `pod.yaml` and `deploy.yaml` exist; `k get po,deploy` (no `-n`) shows `nginx` and `web` 3/3 in `dev`.

## 🟡 E4 — A disposable pod and a Service on a new port (8 min)
Run a throw-away pod that prints `hi` and is removed afterwards. Then expose Deployment `web` as a Service `web-svc`, port 80 to targetPort 8080.

**Verify:** the command prints `hi` and `k get po test` → NotFound; `k get svc web-svc` shows `80/TCP`; `k get svc web-svc -o jsonpath='{.spec.ports[0].targetPort}'` → `8080`.

## 🟡 E5 — Look up field paths and allowed values offline (6 min)
Without opening a browser, find the full path and type of the field that sets a container's CPU limit, and the allowed values of `restartPolicy` for a Pod.

**Verify:** you name `spec.containers.resources.limits` (map of quantities) and `Always`, `OnFailure`, `Never` with the `kubectl explain` commands used.

## 🟡 E6 — Run a Pod from an image in the local registry (10 min)
Push `busybox:1.36` to the local registry as `localhost:5001/busybox:1.36` (podman or docker), then run a Pod `reg` in `dev` from that image that sleeps.

**Verify:** `curl localhost:5001/v2/busybox/tags/list` shows `1.36`; `k -n dev get po reg` → `Running`; `k -n dev get po reg -o jsonpath='{.spec.containers[0].image}'` → `localhost:5001/busybox:1.36`.

## 🔴 E7 — Rebuild the environment from memory (10 min)
Wipe all your shell customisations and your vim configuration, then bring back a working exam-ready terminal (kubectl shortcut, completion, quick dry-run/delete helpers, YAML-friendly vim) **without looking at this page**. Time yourself.

**Verify:** all checks from E1 pass; in vim, `:set ts? sw? et?` → `tabstop=2 shiftwidth=2 expandtab`; open a YAML file, indent a nested key with `>>` and confirm two spaces, no tabs (`:set list`).

---

**🧹 Cleanup:** `k config set-context --current --namespace=default; k delete ns dev; rm -f pod.yaml deploy.yaml`
