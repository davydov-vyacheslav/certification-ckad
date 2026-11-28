# Week 3 — Storage, Packaging, Observability & Services

Days 11–15 of the CKAD program. This week covers persistent storage (PV/PVC/StatefulSets), packaging tools (Helm/Kustomize), health probes, debugging/observability, and Services — a mix of three exam domains:

| Domain | Weight | Covered here |
|--------|--------|--------------|
| Application Design & Build | 20% | Day 11 (Volumes & persistence) |
| Application Deployment | 20% | Day 12 (Helm & Kustomize) |
| Application Observability & Maintenance | 15% | Days 13–14 (Probes; Logs/events/debug/API deprecations) |
| Services & Networking | 20% | Day 15 (Services) |

(Full domain-weight table for all 5 domains: see the top-level [ROADMAP.md](../ROADMAP.md#domain-weights).)

Theory for each day is below: a short summary, the gotchas worth knowing cold, then the official docs to read. Ask the mentor to explain any point further; explanations are grounded in the linked pages.

Difficulty legend and per-week pass criteria: [README.md](../README.md#task-difficulty-legend) · [Progress Tracking](../README.md#weekly-check).

### Day 11 — Volumes & persistence (PV/PVC)

Practice: [practice-day11.md](practice-day11.md)

A volume lives as long as its Pod (`emptyDir` dies with it). For data that must outlive the Pod, use a **PersistentVolume** (PV, the storage) bound to a **PersistentVolumeClaim** (PVC, the request). With dynamic provisioning, a **StorageClass** creates the PV when the PVC appears (kind ships a default `standard` class). Access modes: `ReadWriteOnce` (one node), `ReadOnlyMany`, `ReadWriteMany`, `ReadWriteOncePod` (one Pod).

A **StatefulSet** uses `volumeClaimTemplates`: each replica gets its own PVC (`<template>-<sts>-<ordinal>`) that survives Pod deletion.

**Gotchas**
- A PVC binds to a PV only if class, access modes and size all fit. `storageClassName` must match exactly (`""` means no class, and never matches the default). The PV's modes must include the requested ones, and its capacity must be >= the request. Binding is 1:1.
- `storageClassName` can't be changed on a PVC. Delete and recreate it.
- `volumeBindingMode: WaitForFirstConsumer` (kind's default) delays binding until a Pod uses the PVC. A new PVC that stays `Pending` with no Pod is **normal**. Worry only if a Pod already mounts it or `describe pvc` shows an error.
- Reclaim policy: `Delete` (dynamic default) removes the storage with the PVC. `Retain` keeps the data, and the PV becomes `Released`, not `Available`. It needs manual cleanup before reuse.
- Scaling a StatefulSet down leaves its PVCs. Scaling back up reattaches the same ones. Deleting the StatefulSet keeps PVCs by default too (`persistentVolumeClaimRetentionPolicy`, default `Retain`).
- `hostPath` is a path on the **node**. It is for labs and single-node kind only. `type` adds a check: `Directory`, `DirectoryOrCreate`, `File`, `FileOrCreate`, `Socket`, and others. A bad type or missing path leaves the Pod in `ContainerCreating`. See `describe` events.
- StatefulSet `updateStrategy`: `RollingUpdate` (default) goes one Pod at a time in reverse ordinal order, and `partition: N` updates only ordinals >= N. `OnDelete` ignores template changes until you delete the Pods yourself. If an image change "didn't apply", check this first.

**Read:** [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/) · [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) · [StatefulSet](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/) · [StorageClass binding mode](https://kubernetes.io/docs/concepts/storage/storage-classes/#volume-binding-mode)

### Day 12 — Helm & Kustomize

Practice: [practice-day12.md](practice-day12.md)

**Helm** is a package manager. A chart is a templated bundle of manifests. Installing it creates a release you can `upgrade`, `rollback` and `uninstall`, with per-environment values (`--set` or `-f values.yaml`). **Kustomize** (built into `kubectl -k`) has no templates. A base holds plain manifests, and overlays change names, labels, replicas, images or add patches. On the exam, Helm tasks are usually install/upgrade/rollback of an existing chart. Kustomize tasks are producing env-specific output from a base.

| | Helm | Kustomize |
|---|---|---|
| Input | Go-templated YAML + `values.yaml` | plain valid YAML |
| Reuse | template logic (`if`, loops) | base + overlays/patches |
| History | release revisions (`helm history`, `rollback`) | none, you `apply` the rendered output |
| Typical verbs | install / upgrade / rollback | `kubectl kustomize` / `apply -k` |

**Gotchas**
- Helm values precedence, low to high: chart `values.yaml` → `-f file` (later files win) → `--set` (wins over everything).
- Every install, upgrade and rollback adds a revision. `helm rollback <rel> N` re-applies revision N as a **new** revision (rollback to 1 from 3 makes 4). Preview a past revision with `helm get manifest <rel> --revision N`.
- Kustomize `namePrefix`, `labels`, `images` and `replicas` apply to every matching resource. Use `patches` only for a change on one resource that those can't express.
- `configMapGenerator` / `secretGenerator` add a hash suffix to the name. A data change gives a new name, which makes the referencing Deployment roll. A plain ConfigMap edit does not trigger a rollout.

**Read:** [Helm docs](https://helm.sh/docs/) · [Using Helm](https://helm.sh/docs/intro/using_helm/) · [Kustomize / `kubectl -k`](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/) · [ConfigMap/Secret generators](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#configmapgenerator)

### Day 13 — Probes: liveness, readiness, startup

Practice: [practice-day13.md](practice-day13.md)

Probes let the kubelet judge container health.

| Probe | If it fails | Use for |
|---|---|---|
| Liveness | container is **restarted** | deadlocks (a bad one causes restart loops) |
| Readiness | Pod is removed from Service endpoints, **not** restarted | warm-up, temporary dependency loss |
| Startup | liveness/readiness stay off until it succeeds once | slow-starting apps |

Each probe uses `exec`, `httpGet` or `tcpSocket`, tuned with `initialDelaySeconds`, `periodSeconds`, `failureThreshold`, `successThreshold`.

**Gotchas**
- Time to kill = `failureThreshold × periodSeconds` (3 × 5s ≈ 15s).
- Prefer a `startupProbe` over a big `initialDelaySeconds`. It adapts to the real boot time.
- `successThreshold` must be 1 for liveness and startup. Only readiness can use more.
- Without a liveness probe, the kubelet still restarts a crashed process, but can't spot a hung one. Without a readiness probe, the Pod is Ready as soon as its containers start.
- A failing readiness probe never raises `RESTARTS`. `READY` shows `0/1` while `STATUS` stays `Running`. Climbing restarts mean liveness or a crashing process.
- Liveness and readiness run in parallel, not in sequence. Only the startup probe holds both back.
- Probes are per container. A Pod is Ready only when all its containers are.
- `httpGet` counts 200–399 as success. A path returning 404 keeps the Pod out of rotation even though the server is up.

**Read:** [Liveness, readiness, startup probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/) · [Pod lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)

### Day 14 — Logs, events, debugging & API deprecations

Practice: [practice-day14.md](practice-day14.md)

Toolkit: `logs` (`-f` follow, `--previous` last crashed run, `-c` pick container), `describe`, `get events --sort-by=.lastTimestamp`, `top pod/node` (needs metrics-server), `exec`, `port-forward`, and `debug`.

Debugging order:
1. `get pods`: `Pending`, `CrashLoopBackOff`, `ImagePullBackOff`, or `Running` but not Ready? The status narrows the search.
2. `describe pod`: read Events first. Scheduling, image pull and probe failures show here.
3. `logs` (add `--previous` if it restarted).
4. `exec` / `debug`: `exec` only works once the container exists.

| `kubectl debug` form | What it does |
|---|---|
| `debug <pod> -it --image=busybox --target=<ctr>` | adds an ephemeral container to the running Pod. `--target` lets you see that container's processes |
| `debug <pod> --copy-to=<new>` | clones the Pod so you can change its image or command without touching the original |
| `debug node/<node>` | privileged Pod on the node (rarely needed) |

**Gotchas**
- A **removed** API version isn't just discouraged. The API server rejects it and `apply` errors.
- Check what **this** cluster serves: `kubectl api-resources` (preferred group/version per kind), `kubectl api-versions`, `kubectl explain`.
- `kubectl-convert` is a separate plugin. Always read its diff, because field shapes change too (Ingress `backend.serviceName`/`servicePort` → `backend.service.name`/`service.port.number`).

**Read:** [Debug running pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/) · [Ephemeral containers / `kubectl debug`](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/#ephemeral-container) · [Deprecated API migration guide](https://kubernetes.io/docs/reference/using-api/deprecation-guide/) · [API deprecation policy](https://kubernetes.io/docs/reference/using-api/deprecation-policy/)

### Day 15 — Services: ClusterIP, NodePort, headless

Practice: [practice-day15.md](practice-day15.md)

A Service gives a stable virtual IP and DNS name in front of a changing set of Pods chosen by labels.

| Type | Reachable from | Notes |
|---|---|---|
| ClusterIP (default) | inside the cluster | |
| NodePort | also every node on 30000–32767 | ClusterIP plus a node port |
| LoadBalancer | also an external LB | NodePort plus a cloud LB. Stays `<pending>` on kind without MetalLB |
| Headless (`clusterIP: None`) | DNS returns Pod IPs directly | per-Pod DNS for StatefulSets |

Three ports: `port` (the Service), `targetPort` (the container), `nodePort` (the node). DNS name: `<svc>.<ns>.svc.cluster.local`.

| What `<svc>.<ns>.svc.cluster.local` resolves to | |
|---|---|
| ClusterIP / NodePort / LoadBalancer | the single cluster IP |
| Headless with selector | one record per ready Pod (`<pod>.<svc>.<ns>.svc...` for StatefulSets) |
| Headless without selector, or ExternalName | no cluster IP. Records you define yourself, or a CNAME |

**Gotchas**
- Types nest: NodePort still has its ClusterIP, LoadBalancer still has a NodePort. While an LB is `<pending>`, test through the NodePort.
- Two independent faults break a Service. A **selector** that doesn't match the Pod labels leaves the endpoints empty. A wrong `targetPort` leaves the endpoints filled, but connections fail. Compare `describe svc` with `get pods --show-labels` before editing YAML.
- A headless Service without a selector manages no endpoints. Pair it with a hand-made `EndpointSlice`.

**Read:** [Service](https://kubernetes.io/docs/concepts/services-networking/service/) · [Connecting apps with Services](https://kubernetes.io/docs/tutorials/services/connect-applications-service/) · [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/) · [Headless Services](https://kubernetes.io/docs/concepts/services-networking/service/#headless-services)


## Self-check

Without notes you can: explain why a kind PVC sits `Pending` (`WaitForFirstConsumer`) vs actually broken; bind a static PV by `storageClassName`; install/upgrade/rollback a Helm release and build a Kustomize prod overlay; choose liveness vs readiness vs startup correctly (and tune thresholds); pull `--previous` logs and inject an ephemeral debug container; and fix a no-endpoints Service (selector + targetPort). Re-drill anything shaky.

➡️ **Next:** Week 4 covers Ingress, Gateway API and NetworkPolicies (Days 16–17), CRDs + RBAC (Day 18), quotas, LimitRanges and HPA (Day 19), and container images (Day 20). Then the two [weekx](../weekx/README.md) complex-task sets.
