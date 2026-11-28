# Day 12 — Helm & Kustomize

> Theory: [README.md](README.md#day-12--helm--kustomize)

> Namespace `w3b` for the extra reps below. **Helm** = templated, versioned releases. **Kustomize** = template-free overlays (built into `kubectl -k`). Both are allowed via helm.sh/docs in the exam.
> ℹ️ Helm repo tasks need internet on your machine. Offline? Swap `helm install` for `helm template <chart>` to render locally, or use a chart you've already pulled — the concepts are identical.

---

## 🟢 G1 — Helm lifecycle on a chart
Install a chart as release `web1`, list releases, check its status, then uninstall it. (Use any repo chart you have access to; if offline, scaffold one with `helm create demo` and install `./demo`.)

**Verify:** `helm list` shows `web1 ... deployed`, and pods from the chart appear; after uninstall, `helm list` is empty for it.

## 🟢 G2 — Add a repo & search
Add the Bitnami repo and search it for `nginx`.

**Verify:** the search lists the chart with a version.

## 🟢 G3 — Install with a value
Install `bitnami/nginx` as release `mynx` in `w3b` with `replicaCount=2`. (If the image does not pull, use `helm create demo` and install `./demo`, as in G1; use `./demo` wherever a later task says `bitnami/nginx`, and the Deployment is then named `mynx-demo`.)

**Verify:** `helm -n w3b status mynx` is `deployed`; `k -n w3b get deploy` shows 2 replicas.

## 🟢 G4 — Build a Kustomize base
Create a base with a Deployment + `kustomization.yaml`, then render it.

**Verify:** `k kustomize k/base` prints the Deployment. (`k apply -k k/base` would create it.)

---

## 🟡 Y1 — Change a release, then return to its first state
Install release `web2` from `./demo` overriding `replicaCount=1`. Upgrade it to `replicaCount=3` and to a different image tag via a values file. View the rendered manifests, then **rollback** to revision 1.

**Verify:** after upgrade, the Deployment shows 3 replicas; after `helm rollback web2 1`, it's back to 1.

## 🟡 Y2 — Scale a release up, then undo it
Upgrade `mynx` to `replicaCount=4`, then roll back to the previous revision.

**Verify:** `helm -n w3b get values mynx` reflects the rolled-back value; `helm history` shows the rollback as a new revision.

## 🟡 Y3 — Preview a chart's output and a release's overrides
Render `bitnami/nginx` (or `./demo`) to YAML **without installing**, and print the live values of `mynx`.

**Verify:** `helm template` emits manifests to stdout (nothing is created); `get values` shows user-supplied overrides.

## 🟡 Y4 — Production variant: 3 replicas, pinned image, base untouched
Add an overlay `overlays/prod` that sets **3 replicas** and image `nginx:1.26`.

**Verify:** rendered output shows `replicas: 3` and `image: nginx:1.26`, while the base is untouched.

## 🟡 Y5 — Every production resource is tagged and renamed
Extend the prod overlay to add `commonLabels: {env: prod}` and a `namePrefix: prod-`.

**Verify:** the Deployment is renamed `prod-web` and every resource gains `env: prod`.

---

## 🟡 K1 — Hunt down a hidden failed release
Setup (chart `./demo` from G1; `helm create demo` if missing): `k create ns w3b-k; helm -n w3b-k install ok ./demo; timeout 5 helm -n w3b-k install stuck ./demo --wait --set image.tag=doesnotexist; true`.
`helm -n w3b-k list` shows only `ok`, but a broken release exists. Find it and get rid of it, then install release `shop-web` from `./demo` so it runs 2 replicas (without editing the chart), and make `ok` run 3 replicas.

**Verify:** `helm -n w3b-k list -a` shows `ok` (deployed, rev 2) and `shop-web`, no `stuck`; `k -n w3b-k get deploy` shows `shop-web-demo` with 2 replicas.

## 🟡 K2 — Pending installs and an offline copy of a chart
(1) Show Helm releases in all namespaces that are in the pending state (show the command and output, even if empty). (2) Get chart `bitnami/nginx` (or, if it is unavailable, any repo chart you can reach) onto disk as an unpacked folder without installing it, and name the chart version from its metadata. (3) Show the chart's default configuration and find the key that sets the number of replicas.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — Kustomize base + dev/prod overlays
Using Kustomize, build a shared **base** (a Deployment `web` image `nginx:1.25` + a Service) and two **overlays**. `dev`: every resource name prefixed `dev-`, every resource labelled `env=dev`, 1 replica. `prod`: names prefixed `prod-`, labelled `env=prod`, 4 replicas, image `nginx:1.27`, and CPU/memory limits on the container, without copying the base. Render and apply the prod overlay.

**Verify:** rendered prod resources are named `prod-web`, 4 replicas, `nginx:1.27`, carry `env=prod`, and have the CPU/memory limits from the patch.

## 🔴 R2 — Values precedence (Helm)
Install `bitnami/nginx` (or `./demo`) as release `mynx` in `w3b` where a values file sets `replicaCount` to 2 **and** the command line sets it to 5; show which source wins.

**Verify:** effective `replicaCount` is **5**.

## 🔴 R3 — Resource requests in the prod overlay (Kustomize)
In the prod overlay, give the `web` container resource requests without touching the base files.

**Verify:** the rendered Deployment now has the requests.

## 🔴 R4 — A ConfigMap from a literal, and its rendered name (Kustomize)
Have Kustomize produce a ConfigMap `appcfg` from a literal value, and observe how its name differs in the rendered output.

**Verify:** the ConfigMap is named `appcfg-<hash>` (e.g. `appcfg-abc12de34f`).

## 🔴 K3 — Kustomize canary: totals and traffic split
Setup: a base with Deployments `app-current` (nginx:1.25) and `app-canary` (nginx:1.27), both labelled `app=web` (+ `track=current|canary`), and Service `web` selecting `app=web`; overlay `prod` references the base:
```bash
mkdir -p kc/base kc/prod && cd kc
for t in current canary; do v=$([ $t = current ] && echo 1.25 || echo 1.27); cat > base/$t.yaml <<EOF
apiVersion: apps/v1
kind: Deployment
metadata: {name: app-$t}
spec:
  replicas: 1
  selector: {matchLabels: {app: web, track: $t}}
  template:
    metadata: {labels: {app: web, track: $t}}
    spec: {containers: [{name: web, image: nginx:$v}]}
EOF
done
printf 'apiVersion: v1\nkind: Service\nmetadata: {name: web}\nspec:\n  selector: {app: web}\n  ports: [{port: 80}]\n' > base/svc.yaml
printf 'resources: [current.yaml, canary.yaml, svc.yaml]\n' > base/kustomization.yaml
printf 'namespace: w3b-c\nresources: [../base]\n' > prod/kustomization.yaml
```
In the `prod` overlay (not the base; the Service must stay as is) make the live state **10 Pods in total with 20% of traffic going to the canary**, apply it, then change it to **4 Pods in total with no traffic to the canary**.

**Verify:** first `app-current` 8 + `app-canary` 2 (`k -n w3b-c get deploy`); then `app-current` 4 + `app-canary` 0; Service endpoints = Pods total (`k -n w3b-c get endpointslices -l kubernetes.io/service-name=web`).

**🧹 Cleanup:** `helm -n w3b uninstall mynx; k delete ns w3b w3b-k w3b-c --ignore-not-found; rm -rf k kc values.yaml`
