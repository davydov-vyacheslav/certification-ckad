# Week 1 — Foundations & Core Building Blocks

Days 1–5 of the 20-day CKAD program. This week builds `kubectl` fluency and covers Pods end to end: creation, inspection, debugging, resource requests/limits, QoS classes, init containers, multi-container patterns (sidecar/ambassador/adapter, native sidecars), and the core workload types (Deployment, DaemonSet, ReplicaSet) plus labels/selectors/annotations.

**Domains covered:** primarily **Application Design & Build (20%)** — Days 2–5 (Pods, multi-container patterns, workloads). Day 1 (kubectl fluency, imperative/declarative generation) is a cross-cutting foundation skill rather than its own exam domain. Full breakdown across all 20 days: [ROADMAP.md](../ROADMAP.md#domain-weights).

Theory for each day is below: a short summary, the gotchas worth knowing cold, then the official docs to read. Ask the mentor to explain any point further; explanations are grounded in the linked pages.

**Before Day 1:** [week0/3-cluster-setup-local](../week0/3-cluster-setup-local/README.md) — shell aliases, vimrc, cluster and the kubectl reflexes.

Difficulty legend and per-week pass criteria: [README.md](../README.md#task-difficulty-legend) · [Progress Tracking](../README.md#weekly-check).

### Day 1 — Environment + kubectl fluency

Practice: [practice-day01.md](practice-day01.md)

The exam is a race, so speed with `kubectl` comes before any topic. The winning pattern: generate YAML with an imperative command and `--dry-run=client -o yaml`, then edit only what the command can't set.

**Gotchas**
- `create` fails with `AlreadyExists` on a re-run. `apply` patches and is safe to repeat.
- `--dry-run=client` renders locally, without calling the API server (use it for `> file.yaml`). `--dry-run=server` goes through validation and admission but doesn't save.
- `kubectl run` always makes a Pod, `create deployment` always a Deployment. There is no `--generator` anymore.
- A kubeconfig has three separate lists: clusters, users, contexts. `set-context --current --namespace=X` changes only the current context's default namespace, so you stop typing `-n`.

**Read:** [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/) · [Managing Resources (apply/create)](https://kubernetes.io/docs/concepts/overview/working-with-objects/object-management/) · [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/) · [kubeconfig](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/) · [kubectl overview](https://kubernetes.io/docs/reference/kubectl/)

### Day 2 — Pods I: create, inspect, debug

Practice: [practice-day02.md](practice-day02.md)

A Pod is one or more containers sharing one IP and, optionally, volumes. On the exam you create bare Pods constantly. Learn the debugging trio first.

| Question | Tool |
|---|---|
| Why won't it schedule or start? | `describe pod` → Events |
| What does the API see? | `get pod -o yaml` |
| What did the process print? | `logs` (`--previous` for a crashed container) |
| Run something inside it | `exec` |

**Gotchas**
- Pod `command` replaces the image's ENTRYPOINT, and `args` replaces its CMD. Setting only `command` **drops** the image's default CMD entirely.
- Env vars live in `env` / `envFrom`. `kubectl run --env=K=V` only does static values. For `valueFrom` (ConfigMap, Secret, fieldRef) you need YAML.
- Events expire after about an hour, so for an old failure use `logs --previous`.

**Read:** [Pods](https://kubernetes.io/docs/concepts/workloads/pods/) · [Define command & args](https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/) · [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/) · [Environment variables](https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/) · [Downward API](https://kubernetes.io/docs/tasks/inject-data-application/downward-api-volume-expose-pod-information/)

### Day 3 — Pods II: resources, init containers, QoS

Practice: [practice-day03.md](practice-day03.md)

**Requests** are what the scheduler reserves. **Limits** are the ceiling. CPU over the limit is throttled (slower). Memory over the limit is OOMKilled (the container dies). The request/limit combination gives the QoS class:

| Class | Rule |
|---|---|
| Guaranteed | every container: requests = limits, for both cpu and memory |
| Burstable | something is set, but not all equal |
| BestEffort | nothing set |

Init containers run one after another, each to completion, before any app container starts.

**Gotchas**
- Only `limits` set → requests default to limits → the Pod is **Guaranteed**, not Burstable.
- One mismatched container drops the whole Pod out of Guaranteed.
- Under node memory pressure, eviction order is BestEffort → Burstable → Guaranteed.
- A failing init container keeps the Pod in `Init:N/M` and it is retried. The Pod never reaches `Running`.

**Read:** [Resource management](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/) · [QoS classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/) · [Init containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/) · [Node-pressure eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)

### Day 4 — Multi-container Pod patterns

Practice: [practice-day04.md](practice-day04.md)

Containers in one Pod share `localhost` and can share volumes. That enables three helper patterns:

| Pattern | What it does |
|---|---|
| Sidecar | helps the app without changing it (log shipper, proxy) |
| Ambassador | app talks to `localhost`, the ambassador handles outbound network calls |
| Adapter | converts the app's own output into a standard format for a consumer |

Ambassador vs adapter: ambassador touches outbound network calls, adapter touches output the app already produced.

**Native sidecar** = an init container with `restartPolicy: Always`. It starts before the app containers and keeps running. A Job Pod can finish without waiting for it. A plain second container in a Job would run forever and the Job would never complete.

**Gotchas**
- The field `restartPolicy: Always` inside `initContainers` is the signal, not a version number. (Beta in 1.29, GA in 1.33.)

**Read:** [Sidecar containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/) · [Init containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/) · [Shared volume between containers](https://kubernetes.io/docs/tasks/access-application-cluster/communicate-containers-same-pod-shared-volume/) · [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)

### Day 5 — Workloads + labels, selectors, annotations

Practice: [practice-day05.md](practice-day05.md)

Pick the workload by lifecycle: Deployment (stateless apps), DaemonSet (one Pod per node), StatefulSet (stable identity/storage), Job (run once), CronJob (on a schedule). Labels group objects via selectors. Annotations are extra metadata and can't be selected.

Ownership is by labels, not by reference: Deployment → ReplicaSet → Pods, each matched by selector.

| Selector | Syntax |
|---|---|
| equality | `app=front`, `app!=front` |
| AND | `app=shop,tier=frontend` (comma = AND) |
| set-based | `env in (dev,qa)`, `env notin (dev)` |
| exists / absent | `tier`, `'!tier'` (quote it) |

In YAML, `matchLabels` is equality only. Set-based goes into `matchExpressions` (`In`, `NotIn`, `Exists`, `DoesNotExist`).

**Gotchas**
- Relabel a Pod so it stops matching its ReplicaSet → the RS creates a **new** Pod, and the old one keeps running orphaned.
- A Deployment's `spec.selector` is immutable. To share a Service between two Deployments, add a common extra label to both pod templates.
- Label or annotation? If you could ever write `-l key=value` on it, it's a label.
- `kubectl get all` does NOT show ConfigMaps, Secrets, PVCs, Ingresses, NetworkPolicies, ServiceAccounts, RBAC, or cluster-scoped kinds. To clean up, `kubectl delete ns X`.

**Read:** [Workloads](https://kubernetes.io/docs/concepts/workloads/) · [Labels & selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/) · [Annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/) · [DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/) · [ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/) · [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)


## Self-check

Without notes you can: do the day-1 🟡 tasks (imperative→declarative generation, ConfigMap/Secret from literals, ReplicaSet YAML) in under 5 minutes; generate any object's YAML with `$do` and edit it in vim under a minute; produce all three QoS classes on demand; wire init containers and a native sidecar; and slice pods with equality, set-based, and negative label selectors. Shaky on any of these? Re-run that section before moving on.

➡️ **Next:** Week 2 covers ConfigMaps, Secrets & ServiceAccounts, SecurityContext, Deployment rollouts, and strategies/Jobs — same format, fresh tasks.
