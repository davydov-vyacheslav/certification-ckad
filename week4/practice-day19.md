# Day 19 — Quotas, LimitRanges & HPA — Practice

> Task IDs are kept from the original Day 18 set (split into Day 18 + Day 19), so gaps in numbering are intentional. Theory: [README.md](README.md), Day 19.

## 🟢 G7 — ResourceQuota: pod count
Create namespace `w4f`, then a ResourceQuota in it capping pods at 3.

**Verify:** the 4th pod creation fails with `exceeded quota`.

## 🟡 Y1 — Namespace is capped, yet bare pods are still admitted
In namespace `team-y` (create it): apply a ResourceQuota capping the namespace to `cpu=1`, `memory=1Gi`, `pods=3`, and requiring requests; add a LimitRange giving each container a default request/limit. Show that a bare pod (no requests) is accepted because the LimitRange fills them in, but a 4th pod is rejected.

**Verify:** `p1` has injected requests/limits; the 4th pod is rejected with `exceeded quota`. Without the LimitRange, a bare pod would be rejected because the quota requires requests.

## 🟡 Y8 — Containers without resources get defaults automatically
Add a LimitRange so containers without explicit resources get default requests/limits.

**Verify:** the bare pod has injected requests/limits.

## 🟡 Y9 — A bare pod is refused until defaults exist
Add a ResourceQuota requiring `requests.cpu`. Show a bare pod is rejected **without** a LimitRange, but accepted once the LimitRange (Y8) supplies defaults.

**Verify:** without defaults the pod is rejected; with the LimitRange it's admitted.

## 🟡 K1 — Fit a Deployment into a tight namespace
Setup:
```bash
k create ns w4f-k
k -n w4f-k apply -f - <<'EOT'
apiVersion: v1
kind: ResourceQuota
metadata: {name: rq}
spec:
  hard: {pods: "4", requests.cpu: "800m", requests.memory: 1Gi, limits.cpu: "1600m", limits.memory: 2Gi}
---
apiVersion: v1
kind: LimitRange
metadata: {name: lr}
spec:
  limits:
  - type: Container
    max: {cpu: 300m, memory: 300Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: reporter}
spec:
  replicas: 1
  selector: {matchLabels: {app: reporter}}
  template:
    metadata: {labels: {app: reporter}}
    spec:
      containers:
      - name: c
        image: nginx
        resources: {requests: {cpu: 100m, memory: 128Mi}, limits: {cpu: 200m, memory: 256Mi}}
EOT
```
Make `reporter` run 4 replicas, each container asking for and capped at **double** its current CPU and memory, with no Pod refused. Set the namespace's constraints so that **exactly 5 Pods** of this size fit, no more.

**Verify:** 4 replicas `Running`; `k -n w4f-k describe quota rq` shows the 4 Pods use exactly 4/5 of every limit (`pods 4/5`, requests and limits at 80%), so one more Pod fits and a sixth would not.

## 🟡 K2 — Pods with memory outside 100–500Mi are refused
Namespace `lr19`. Every Pod created there must have memory between `100Mi` and `500Mi` in total, enforced by an object named `mem-limits`. Show that this rule is visible in the namespace description. Create Pod `ok` (`nginx`) with memory request and limit `250Mi`, and Pod `big` (`nginx`) with memory limit `800Mi`. Show that `ok` is created while `big` is rejected, and the rejection message.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K3 — A Pod asking for more than the namespace allows is refused
Namespace `q19x`. An object named `rq` must cap the namespace's totals: requests cpu `1`, memory `1Gi`; limits cpu `2`, memory `2Gi`. Try to create Pod `over` (`nginx`): requests cpu `2`, memory `3Gi`, limits cpu `3`, memory `4Gi`. Then Pod `fits` (`nginx`): requests cpu `500m`, memory `1Gi`, limits cpu `1`, memory `2Gi`. Show the rejection for `over` (message), the creation of `fits` and the current quota usage.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K4 — An autoscaler the API accepts, reacting to CPU and memory
Setup: `k create ns w4f-h; k -n w4f-h create deploy cherry-app --image=nginx --replicas=2; k -n w4f-h set resources deploy cherry-app --requests=cpu=50m,memory=64Mi` and save the old HPA manifest as `hpa-old.yaml`:
```yaml
apiVersion: autoscaling/v2beta1
kind: HorizontalPodAutoscaler
metadata: {name: cherry-hpa, namespace: w4f-h}
spec:
  scaleTargetRef: {apiVersion: apps/v1, kind: Deployment, name: cherry-app}
  minReplicas: 1
  maxReplicas: 3
  metrics:
  - type: Resource
    resource: {name: cpu, targetAverageUtilization: 50}
```
The API server rejects it. Produce an equivalent autoscaler the current API accepts, keeping `cherry-app` between 2 and 5 replicas and reacting to CPU (as before) **and** to memory (average utilization 80%). Apply it.

**Verify:** `k -n w4f-h get hpa cherry-hpa` shows two targets (`cpu`, `memory`), `MINPODS 2`, `MAXPODS 5`.

## 🔴 R7 — Cap object counts, and limit only Pods without resources
Namespace `w4f` may hold at most 2 Deployments and 5 Services (name this limit `objq`). Separately (name it `beq`), at most 2 Pods that declare no requests or limits may exist there; Pods that do declare them must not be affected by it.

**Verify:** a 3rd Deployment is rejected by `objq`; a 3rd pod **with no requests/limits** is rejected by `beq`, while pods that set requests/limits are unaffected by it.

---

## HPA — Horizontal Pod Autoscaler (second tier set: 🟢 → 🟡 → 🔴; theory in [week4/README.md](README.md), Day 19)

> Namespace `hpa-demo`. Needs a working metrics-server (`k top nodes` returns numbers). `TARGETS` shows `<unknown>` for the first 30–60 s: wait, then re-run.

## 🟢 HPA.1 — Autoscale imperatively (8 min)
In namespace `hpa-demo`, create a Deployment `web` (image `nginx`, 1 replica, `resources.requests.cpu: "100m"`). Autoscale it to min 2, max 8, targeting 60% CPU. Verify the HPA exists and shows the correct target.

**Verify:** `MINPODS=2`, `MAXPODS=8`, target `60%`. `TARGETS` shows `<unknown>` briefly until metrics-server syncs — wait ~60 s and re-run; it should show a real utilisation value. `REPLICAS` will jump to 2 immediately (minReplicas=2).

Then, from `k describe hpa web`, state which component supplies the metric and what exactly is compared with the 60% target.

## 🟡 HPA.2 — api scales on CPU and memory from a manifest (12 min)
In namespace `hpa-demo`, create a Deployment `api` (image `nginx`, 2 replicas) with `requests.cpu: "50m"` and `requests.memory: "64Mi"`. Write a declarative HPA `api-hpa` that:
- Targets the `api` Deployment
- min 2, max 6 replicas
- Scales on CPU at 70% **and** memory at 100Mi average value
- Uses `autoscaling/v2`

**Verify:** `describe` shows two metrics entries — CPU at 70% target and Memory at 100Mi target. `MINPODS=2`, `MAXPODS=6`. After metrics-server syncs, both TARGETS columns show real values.

Explain in one sentence what `averageUtilization` is a percentage of, and why memory uses `averageValue` here. Look up the field with `k explain hpa.spec.metrics.resource.target`.

## 🔴 HPA.3 — Faster scale-down, and what happens on a manual scale (15 min, excluding the 30 s waits)
Using the `web` HPA from HPA.1:

1. Make the HPA wait only **30 seconds** before removing replicas (the default is 300 s — you want faster demos).
2. Manually scale `web` to 5 replicas. Observe what happens after the next HPA sync (~15–30 s). Explain *why*.
3. Remove the HPA (not the Deployment). Note the replica count right before removal and confirm it stays at that value (deleting an HPA does not scale back).

**Verify:** `kubectl -n hpa-demo get hpa` → no resources; the Deployment still exists with the same replica count it had just before the HPA was removed.

---

**🧹 Cleanup:** `k delete ns w4f team-y w4f-k w4f-h hpa-demo lr19 q19x --ignore-not-found`
