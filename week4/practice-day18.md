# Day 18 — CRDs & RBAC/auth — Practice

## 🟢 G1 — Install a CRD and create a custom resource
Apply the `Widget` CRD [assets/day-18/widget-crd.yaml](assets/day-18/widget-crd.yaml), then discover it and create a `Widget` instance named `gadget` with `size: large`.


**Verify:** `k get widgets` lists `gadget`; `k describe widget gadget` shows `size: large`.

## 🟢 G2 — Define a CRD
Write your own CRD (do not reuse the Widget one) for a namespaced kind `Sprocket` in group `tools.example.org`, plural `sprockets`, version `v1`, with an integer field `spec.teeth`. Apply it, confirm the API knows it, then create a `Sprocket` named `s1` with `teeth: 12` in `default`.

**Verify:** `k api-resources | grep sprockets` shows `tools.example.org/v1`; `k get sprockets` lists `s1`.

## 🟢 G3 — Create a custom resource
Create namespace `w4d`, then a `Widget` named `w1` with `size: large` in it.

**Verify:** `k -n w4d get widgets` lists `w1`.

## 🟢 G4 — Inspect via short name
Get and describe the widget using its **short name**.

**Verify:** `wg` resolves to `widgets`; describe shows `spec.size: large`.

## 🟢 G5 — Role + RoleBinding (user)
Create namespace `w4e`. Let user `dev` `get/list/watch` pods in it. Verify with impersonation.

**Verify:** `list` → yes, `delete` → no.

## 🟢 G6 — Bind to a ServiceAccount
Grant the same read access to ServiceAccount `ci` in `w4e`.

**Verify:** the SA can list pods.

## 🟡 Y2 — Widgets with a bad or missing size are refused
Extend the CRD so `size` is **required** and only accepts `small|medium|large` (enum); show an invalid CR is rejected.

**Verify:** the `huge` widget is **rejected** (not in enum); a widget with no `size` is rejected (required).

## 🟡 Y3 — `kubectl get` shows each widget's size
Add `additionalPrinterColumns` so `kubectl get widgets` shows a `SIZE` column.

**Verify:** `k -n w4d get widgets` now has a `SIZE` column populated from `.spec.size`.

## 🟡 Y4 — Widgets exist cluster-wide, outside any namespace
Explain the change to make a CRD cluster-scoped instead of namespaced, and what differs when using it.

**Verify (concept):** cluster-scoped CRs are created/listed **without** `-n` (e.g. `k get widgets` returns all of them, with no NAMESPACE column), and `metadata.namespace` is not set.

## 🟡 Y5 — Serve two API versions while persisting only one
The CRD needs a `v2` added alongside `v1`. Which version flag matters for storage, and how many can be `storage: true`?

**Verify (concept):** exactly **one** version may have `storage: true` (how objects are persisted); multiple can be `served: true` (clients may read/write them).

## 🟡 Y6 — auditor can read pods in every namespace
Grant user `auditor` read access to pods in **all** namespaces.

**Verify:** `auditor` can list pods in any namespace.

## 🟡 Y7 — A pod can list pods only in its own namespace
Run a pod as `ci` and from inside confirm it can list pods (via the mounted token) but not in other namespaces.

**Verify:** the in-pod kubectl (using the SA token) lists `w4e` pods but is denied in `default`.

## 🔴 R1 — Least-privilege RBAC for a ServiceAccount
ServiceAccount `viewer` in `team-x` must be able to read Pods in that namespace (including listing and watching them) and do nothing else, anywhere. Prove it can list pods but cannot delete pods or read secrets, using `kubectl auth can-i --as=...`.

**Verify:** `get`, `list` and `watch` on pods in `team-x` return `yes`; `delete pods`, `get secrets` in `team-x`, and `list pods` in `default` return `no`.

## 🔴 R2 — Desired and observed state updated independently
Change the CRD so that updates to a custom resource's desired state and to its observed state are handled independently, and explain the effect.

**Verify (concept):** with that separation in place, `spec` and `status` are updated via **separate** API endpoints — a normal update to `spec` won't clobber `status` and vice-versa.

## 🔴 R3 — Omitted field gets a value
A custom resource created without `size` must end up with `size` = `medium`; verify that.

**Verify:** prints `medium` even though it wasn't specified.

## 🔴 R4 — CR + controller (operator concept)
Explain the relationship between a CRD/CR and an operator, given the exam only asks you to *create the CR*.

**Verify (concept):** creating a `Widget` is inert unless a controller is watching `widgets` and acting on them.

## 🔴 R5 — Restrict to a named object
`dev` must be able to read and modify the ConfigMap `app-config` in `w4e` and no other object.

**Verify:** access is limited to `app-config`.

## 🔴 R6 — Role that collects rules from labelled roles
Create ClusterRole `monitoring-pods` (read-only `get`/`list` on pods, carrying the label `rbac.example.com/aggregate-to-monitoring: "true"`). Then create ClusterRole `monitoring` that has no rules of its own but automatically acquires the rules of every ClusterRole labelled `rbac.example.com/aggregate-to-monitoring: "true"`.

**Verify:** `k get clusterrole monitoring -o yaml` lists the pod read rules, although you never wrote them into `monitoring`; a new ClusterRole with the same label later extends `monitoring` without editing it.

---

**🧹 Cleanup:** `k delete ns w4d w4e team-x; k delete crd widgets.example.com sprockets.tools.example.org; k delete clusterrole pod-reader-cluster monitoring monitoring-pods --ignore-not-found; k delete clusterrolebinding auditor-read --ignore-not-found`
