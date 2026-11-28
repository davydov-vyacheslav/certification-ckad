# Week 2 — Configuration, Security & Deployment Lifecycle

Days 6–10. Covers two CKAD exam domains directly:

| Domain | Weight | Covered here |
|--------|--------|--------------|
| Application Environment, Configuration & Security | 25% | Days 6–8 (ConfigMaps, Secrets & ServiceAccounts, SecurityContext) |
| Application Deployment | 20% | Days 9–10 (rollouts/rollbacks, strategies, Jobs & CronJobs) |

(Full domain-weight table and schedule: [ROADMAP.md](../ROADMAP.md).)

**Format:** theory per day (below) + graded tasks (🟢 basic → 🟡 exam-level → 🔴 stretch) in `practice-day0N.md`, — attempt the task before asking the mentor for a hint. Disposable per-section namespaces in the practice files; clean up with the `🧹 Cleanup` line at the end of each practice file.

Theory for each day is below: a short summary, the gotchas worth knowing cold, then the official docs to read. Ask the mentor to explain any point further; explanations are grounded in the linked pages.

Difficulty legend and per-week pass criteria: [README.md](../README.md#task-difficulty-legend) · [Progress Tracking](../README.md#weekly-check).

### Day 6 — ConfigMaps

Practice: [practice-day06.md](practice-day06.md)

A ConfigMap keeps non-secret config outside the image, so one image runs in dev, stage and prod. Create it from literals, files or a directory. Use it three ways:

| Method | What you get | Updates in a running Pod? |
|---|---|---|
| `env[].valueFrom.configMapKeyRef` | one key → one env var (you can rename it) | No, env is read once at start |
| `envFrom.configMapRef` | all keys → env vars (names unchanged) | No |
| Volume mount (whole map or `items`) | keys → files | Yes, eventually. Never for `subPath` mounts |

What becomes the key:

| Flag | Result |
|---|---|
| `--from-literal=K=V` | key `K` |
| `--from-file=path/f` | key = filename, value = whole file |
| `--from-file=mykey=path/f` | key `mykey` |
| `--from-file=./dir/` | one key per file |
| `--from-env-file=f` | each `KEY=VALUE` line becomes its own key |

**Gotchas**
- A missing ConfigMap or key leaves the Pod in `CreateContainerConfigError`.
- `configMapKeyRef.optional: true` tolerates a missing key or map for that one reference. `envFrom.configMapRef.optional: true` tolerates a missing map. There is no per-key `optional` in `envFrom`.
- `--from-file` and `--from-env-file` on the same file give very different results: one key with the whole content vs one key per line.

**Read:** [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/) · [Configure a Pod to use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)

### Day 7 — Secrets & ServiceAccounts

Practice: [practice-day07.md](practice-day07.md)

A Secret is a ConfigMap for sensitive data. You consume it the same three ways (`secretKeyRef`, `envFrom.secretRef`, volume). A ServiceAccount (SA) is the identity a Pod uses to talk to the API server. Every Pod gets the namespace's `default` SA unless you set `serviceAccountName`.

| Secret type | Used for | Create with |
|---|---|---|
| `Opaque` (default) | arbitrary key/value | `create secret generic` |
| `kubernetes.io/dockerconfigjson` | private image pulls (via `imagePullSecrets`) | `create secret docker-registry` |
| `kubernetes.io/tls` | `tls.crt` + `tls.key` | `create secret tls` |

Others exist (`basic-auth`, `ssh-auth`). The type only changes which keys Kubernetes expects. It adds no encryption and no access control.

**Gotchas**
- base64 is encoding, not encryption. Anyone who can `get` the Secret can `base64 -d` it. RBAC on `secrets` is the real boundary. At rest, protection depends on etcd (encryption at rest is opt-in).
- `--from-literal=password=...` lands in shell history. Use `--from-file` when it matters.
- Modern clusters auto-mount a short-lived, auto-rotated token at `/var/run/secrets/kubernetes.io/serviceaccount`. Turn it off with `automountServiceAccountToken: false`.
- A projected `serviceAccountToken` volume lets you pick `audience` and `expirationSeconds`. Use it for services other than the API server.
- A ServiceAccount has zero permissions by itself. What it can do is decided by RBAC (Day 18).

**Read:** [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/) · [Distribute credentials securely](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/) · [Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/) · [Configure SA for Pods](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/) · [Encrypt data at rest](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/)

### Day 8 — SecurityContext & capabilities

Practice: [practice-day08.md](practice-day08.md)

A `securityContext` limits what Pods and containers may do. Pod level applies to all containers. Container level overrides it, field by field. The usual exam ask is the "restricted" combo: run as non-root, drop all capabilities, read-only root filesystem, no privilege escalation.

| Field | Pod level | Container level |
|---|---|---|
| `runAsUser` / `runAsGroup` / `runAsNonRoot` | yes | yes (wins) |
| `seccompProfile` | yes | yes |
| `fsGroup`, `sysctls` | yes | no |
| `capabilities` | no | yes |
| `readOnlyRootFilesystem`, `allowPrivilegeEscalation`, `privileged` | no | yes |

**Gotchas**
- `runAsNonRoot: true` is a check, not a UID picker. If the image runs as root and you set no `runAsUser`, the container won't start. Pair it with a non-zero `runAsUser`.
- Capabilities are per container. Each container has its own `drop` and `add` lists.
- With `readOnlyRootFilesystem: true`, mount an `emptyDir` for any path the app must write to.
- The four restricted settings cover different risks (who, host access, disk writes, setuid), so you need all of them.
- Pod Security Standards levels, low to high: `privileged`, `baseline`, `restricted`.

**Read:** [Configure a security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/) · [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/) · [Pod Security Admission](https://kubernetes.io/docs/concepts/security/pod-security-admission/)

### Day 9 — Deployments: rollouts & rollbacks

Practice: [practice-day09.md](practice-day09.md)

A Deployment manages ReplicaSets. Changing the pod template (image, env, labels, resources) makes a new ReplicaSet and a new revision. `RollingUpdate` (default) swaps Pods gradually using `maxSurge` and `maxUnavailable`. `Recreate` kills all old Pods first.

Core commands: `set image` → `rollout status` → `rollout history` → `rollout undo [--to-revision=N]`.

**Gotchas**
- Only a `spec.template` change creates a revision. Scaling or changing `strategy` does not.
- `rollout restart` forces a new rollout without a template change (it patches a timestamp annotation). Handy to reload mounted config.
- Each revision is a ReplicaSet kept at 0 replicas, up to `revisionHistoryLimit` (default 10). `undo` scales an old one back up. A pruned revision can't be restored.
- `maxSurge` is extra Pods above `replicas`, `maxUnavailable` is Pods allowed below it. Default 25% / 25%. Both `0` is invalid.
- `rollout pause` lets you stack several edits and `resume` ships them as one revision.
- `--record` is deprecated. Set the history note yourself: `kubectl annotate deployment X kubernetes.io/change-cause="..."`.
- `minReadySeconds` (default 0) is how long a new Pod must stay Ready before it counts as available. A larger value slows the rollout on purpose.

**Read:** [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/) · [kubectl rollout](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/)

### Day 10 — Deployment strategies + Jobs & CronJobs

Practice: [practice-day10.md](practice-day10.md)

Kubernetes has no canary or blue-green object. You build them from Deployments, a Service and labels.

| Strategy | How | Trade-off |
|---|---|---|
| Canary | small second Deployment, both share the Service's selector label | traffic split follows replica counts (1 of 5 Pods ≈ 20%). Rollback = scale canary to 0 |
| Blue/green | two Deployments with distinct labels, the Service selects one | cutover is one selector patch, instant rollback. All-or-nothing, 2x capacity for a while |

A Job runs Pods to successful completion. A CronJob creates Jobs on a cron `schedule`.

| `concurrencyPolicy` | If the previous Job is still running |
|---|---|
| `Allow` (default) | starts the new Job anyway |
| `Forbid` | skips this run |
| `Replace` | kills the old Job, starts the new one |

**Gotchas**
- A Job's Pod `restartPolicy` must be `Never` or `OnFailure`, never `Always`.
- `backoffLimit` (default 6) counts failed attempts for the whole Job. Retries back off exponentially (10s, 20s, 40s, max 6 min).
- `completions` = how many successes are needed. `parallelism` = how many Pods run at once.
- `activeDeadlineSeconds` is a hard cap on total Job runtime, retries included.
- `startingDeadlineSeconds` (CronJob) is how late a missed run may still start. It is about lateness, not overlap.
- `ttlSecondsAfterFinished` cleans up finished Jobs and their Pods automatically.

**Read:** [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/) · [CronJobs](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) · [Canary deployments](https://kubernetes.io/docs/concepts/cluster-administration/manage-deployment/#canary-deployments)

## Self-check

Without notes you can: write a Secret mount from scratch; project a ConfigMap as both env and files (and know `--from-file` vs `--from-env-file`); explain base64 ≠ encryption; build the "restricted" hardened Pod (non-root, drop ALL, RO rootfs, no-priv-esc); drive a rollout through `set image` → `status` → `undo --to-revision`; and stand up a canary/blue-green with shared labels + a Service selector. Re-drill any shaky day before moving on.

➡️ **Next:** Week 3 covers Volumes/persistence, Helm & Kustomize, Probes, logs/events/debugging, and Services.
