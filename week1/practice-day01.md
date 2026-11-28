# Day 1 — Environment + kubectl fluency

> Theory: [README.md](README.md#day-1--environment--kubectl-fluency)

## 🟢 G1 — Bootstrap and prove your tooling
Create a namespace `dev`. Make `dev` your default namespace. 

**Verify:** `k get pods` now runs against `dev` without `-n dev`.

## 🟢 G2 — Generate, don't create
Produce (without creating it) the YAML for a Pod named `web` using image `nginx`, saved to `web.yaml`.

**Verify:** `web.yaml` contains a `kind: Pod` manifest and nothing was created (`k get pod web` → NotFound).

## 🟢 G3 — Imperative create + read back
Create a Deployment `api` (`nginx`) imperatively, then print just its label set.

**Verify:** output shows `{"app":"api"}`.

## 🟢 G4 — One-off throwaway Pod
Run a Pod that prints `hello` and is **automatically removed** when it exits.

**Verify:** `hello` prints; `k get pod tmp` → NotFound afterward. `--rm` cleans up, `--restart=Never` makes it a Pod (not a Deployment).

## 🟢 K1 — Generate a Namespace and a ResourceQuota as files
Without creating anything in the cluster, prepare two files: `ns.yaml` (Namespace `ck-ns`) and `quota.yaml` (a quota `ck-q` in `ck-ns` capping the namespace's total consumption at cpu `1`, memory `1G`, and `2` pods). Show that neither the namespace nor the quota exists before applying. Then apply both files and show the quota values in `ck-ns`.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 Y1 — Preview manifests without creating anything
Without creating anything in the cluster, generate (a) a Pod manifest for image `nginx:1.27` named `web`, and (b) a Deployment manifest named `api2`, image `httpd`, 3 replicas (save the Pod manifest to `web-pod.yaml`; `api` from G3 already exists). Then actually create only the Deployment. Then switch your default namespace back to `default`.

**Verify:** `cat web-pod.yaml` shows `kind: Pod`; `k get deploy -n dev api2` shows 3/3.

## 🟡 Y2 — A 4-replica Deployment from a saved manifest, namespace as default
In namespace `w1`, generate a Deployment `nginx` with **4 replicas** to a file, then create it, then set `w1` as your default namespace.

**Verify:** 4 pods Running; subsequent commands no longer need `-n w1`. **(Reset later: `k config set-context --current --namespace=default`.)**

## 🟡 Y3 — Report a Deployment's image and its Pods by age
For Deployment `nginx` in `w1`: print its container image(s), then list its pods sorted by creation time.

**Verify:** image prints `nginx`; pods list oldest→newest.

## 🟡 Y4 — Find the field that sets the user a container runs as
Without leaving the terminal, find the full field path to set a container's **runAsUser**.

**Verify:** `explain` confirms `runAsUser <integer>` under the container's `securityContext`.

## 🟡 Y5 — App config and a token prepared without writing YAML
In `w1`, create a ConfigMap `appcfg` (`ENV=prod`, `TIER=web`) and a Secret `appsec` (`token=abc123`) imperatively, then list both.

**Verify:** both objects list; `k -n w1 get secret appsec -o jsonpath='{.data.token}' | base64 -d; echo` → `abc123`.

## 🔴 R1 — The 5-minute speed drill (do this against the clock)
Start a timer. In namespace `drill`: create the namespace and make it your default; run `shop` (`nginx`, 4 replicas, **its Pods carry `tier=frontend`**), then grow it to 6; make it reachable inside the cluster as `shop-svc` on port 80; then prove it from a throwaway pod that leaves nothing behind and prints the response. Also make vim safe for YAML. Target: **under 5 minutes**.

**Verify:** `k get deploy shop` → 6/6; `k get pods -l tier=frontend` → 6 pods; the probe prints the nginx welcome HTML.

## 🔴 R2 — Custom-columns report
List all pods in `w1` showing **NAME, NODE, PHASE** as columns (nothing else).

**Verify:** three clean columns.

## 🔴 R3 — Every image in the cluster, deduped
Print a deduplicated list of **all container images** running across **all namespaces**.

**Verify:** a unique, sorted image list.

## 🔴 R4 — Label + annotate + extract
In `w1`, create Pod `p` (`nginx`) with label `team=blue`; afterwards, without recreating it, add annotation `owner=alice`; then print only the annotation's value.

**Verify:** prints `alice`.

**🧹 Cleanup:** `k delete ns w1; rm -f web.yaml dep.yaml; rm -f web-pod.yaml; k config set-context --current --namespace=default; k delete ns dev drill --ignore-not-found; k delete ns ck-ns --ignore-not-found`
