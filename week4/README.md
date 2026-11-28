# Week 4 — Networking, Security Extensions, Quotas & Container Images

This week centers on **Services & Networking**: Ingress, the Gateway API, and NetworkPolicies. Day 18 covers **CRDs and RBAC**, Day 19 **quotas, LimitRanges and HPA**. Day 20 covers **container images** (build, export, push, run). The program closes with two sets of complex tasks, [weekx/](../weekx/README.md).

Theory for each day is below: a short summary, the gotchas worth knowing cold, then the official docs to read. Ask the mentor to explain any point further.

Difficulty legend and per-week pass criteria: [README.md](../README.md#task-difficulty-legend) · [Progress Tracking](../README.md#weekly-check).

### Day 16 — Ingress & Gateway API ⏱️ ~2h

Practice: [practice-day16.md](practice-day16.md)

> 🔧 **Prereq:** the ingress-nginx controller from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md). Confirm: `k get pods -n ingress-nginx`.

A Service gets you to a set of Pods. An **Ingress** adds HTTP(S) routing at the edge (host/path → Service). An **Ingress controller** (e.g. ingress-nginx) does the work. You set `ingressClassName`, rules, a required `pathType`, an optional default backend, and TLS via a `kubernetes.io/tls` Secret.

**Gateway API** is the newer model, split by role: **GatewayClass** (infra type), **Gateway** (listener/LB), **HTTPRoute** (routing rules). It has weighted `backendRefs` (traffic split), `matches.headers` (header routing) and `filters` (rewrites) as normal fields, where Ingress needs controller-specific annotations.

| pathType | Match rule | Rule `/pre` matches |
|---|---|---|
| `Exact` | full path, case-sensitive | `/pre` only |
| `Prefix` | per `/`-separated segment | `/pre`, `/pre/`, `/pre/x`, but NOT `/prefix` |
| `ImplementationSpecific` | up to the controller (e.g. regex/rewrite) | controller-defined |

**Gotchas**
- `Prefix` is segment-wise, not a string prefix: `/pre` does not match `/prefix`.
- With several matching paths, the **longest path wins**, not the YAML order.
- Installing Gateway API CRDs gives no working Gateway. You also need a controller for your `gatewayClassName`. The exam grades your manifests either way.
- A Gateway API route pointing at a Service in another namespace needs a **ReferenceGrant** in the target namespace.

**Read:** [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/) · [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) · [Ingress controllers](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)

### Day 17 — NetworkPolicies ⏱️ ~2h

Practice: [practice-day17.md](practice-day17.md)

> ⚠️ **Prereq:** these tasks need a **policy-enforcing CNI**. Use the **`netpol` kind cluster with Calico** ([assets/day-17/](assets/day-17/README.md), `./setup-netpol.sh create`; context `kind-netpol`) **or** a Killercoda scenario. On the default kind cluster, policies apply but are **not enforced**, so you'd see no effect and learn the wrong lesson.

By default every Pod can talk to every Pod. A **NetworkPolicy** restricts traffic for the Pods its `podSelector` selects. Once any policy selects a Pod for a direction (Ingress/Egress), only what is explicitly allowed gets through. Pods that no policy selects stay fully open. Rules use `podSelector`, `namespaceSelector`, `ipBlock` and `ports`.

**The most-tested detail: AND vs OR inside `from`/`to`.** Separate list items (two `-`) = **OR**. Both keys under one `-` = **AND**.

```yaml
# OR — app=client in the policy's own namespace, OR anything in a trusted ns
- from:
  - podSelector: { matchLabels: { app: client } }
  - namespaceSelector: { matchLabels: { team: trusted } }
# AND — only app=client Pods that are ALSO in a trusted-labeled namespace
- from:
  - podSelector: { matchLabels: { app: client } }
    namespaceSelector: { matchLabels: { team: trusted } }
```

**Gotchas**
- One YAML hyphen is the whole difference. The exam tests it on purpose.
- Policies only add up (union). There is no deny rule and no priority. To tighten access, edit the existing policy.
- `podSelector: {}` means "all Pods in the namespace". With the direction in `policyTypes` and no rules, that is default-deny.
- List the direction in `policyTypes`. Without `Egress` there, your `egress` rules don't restrict anything.
- Egress policy blocks **DNS** too. Add a rule allowing UDP+TCP 53 to kube-dns (usually a `namespaceSelector` for `kube-system`). The symptom looks like `bad address 'foo'`, not a timeout.
- `ipBlock` matches by CIDR (supports `except`). It sits next to the selectors under `from`/`to` as an alternative match.

**Read:** [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/) · [Declare a network policy](https://kubernetes.io/docs/tasks/administer-cluster/declare-network-policy/)

### Day 18 — CRDs & RBAC/auth ⏱️ ~1.5h

Practice: [practice-day18.md](practice-day18.md)

A **CRD** adds a new kind to the API. A custom resource (CR) is an instance of it. On the exam you write the CRD and CR, not the controller. **RBAC**: a Role/ClusterRole lists allowed verbs on resources, a RoleBinding/ClusterRoleBinding gives it to a user, group or ServiceAccount. Check with `kubectl auth can-i ... --as=...`.

| Role | Bound by | Effective scope |
|---|---|---|
| Role | RoleBinding | that namespace |
| ClusterRole | RoleBinding | the ClusterRole's rules, limited to the binding's namespace (reuse one role in many namespaces) |
| ClusterRole | ClusterRoleBinding | all namespaces |
| Role | ClusterRoleBinding | invalid |

**Gotchas**
- CRD versions: many can be `served: true`, exactly one must be `storage: true`. `scope: Cluster` resources have no namespace (no `-n`).
- `resourceNames` only narrows verbs on an existing named object (`get`, `update`, `delete`). It can't limit `list`, `watch` or `create`.
- Aggregated ClusterRole: `aggregationRule.clusterRoleSelectors` fills its rules from every ClusterRole with a matching label (that's how built-in `view`/`edit`/`admin` extend).

**Read:** [CRDs](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/) · [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

### Day 19 — Quotas, LimitRanges & HPA ⏱️ ~1.5h

Practice: [practice-day19.md](practice-day19.md)

**ResourceQuota** caps total usage per namespace. **LimitRange** sets per-container defaults, min and max. **HPA** (below) scales replicas on metrics.

**Gotchas**
- A quota on `requests.cpu`/`requests.memory` rejects Pods that don't declare them. A LimitRange `defaultRequest` injects them at admission, before the quota check.
- A quota with `scopes: ["BestEffort"]` can only limit `pods`. To also cap object counts you need a second ResourceQuota. Scopes: `BestEffort`/`NotBestEffort`, `Terminating`/`NotTerminating`.
- Request order: authentication → authorization (RBAC) → admission (LimitRanger, quota, Pod Security). So `can-i` can say yes and the request is still rejected.

**Read:** [Resource Quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/) · [Limit Ranges](https://kubernetes.io/docs/concepts/policy/limit-range/)

#### HPA — Horizontal Pod Autoscaler

An **HPA** watches a Deployment, StatefulSet or ReplicaSet and changes its replica count to keep a metric near a target. It re-checks every 15 s by default and reads CPU/memory from **metrics-server**.

HPA adds or removes **Pods**. VPA changes a Pod's requests/limits (separate add-on). Cluster Autoscaler adds or removes nodes. On the exam, "autoscale" means HPA unless stated otherwise.

##### Prereq: metrics-server (kind)

```bash
kubectl -n kube-system get deployment metrics-server
kubectl top nodes    # should show CPU/memory
kubectl top pods
```

If `kubectl top` hangs, re-apply the insecure-TLS patch:

```bash
kubectl -n kube-system patch deployment metrics-server --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

##### The key fields

Use `autoscaling/v2` (`kubectl explain hpa --api-version=autoscaling/v2`). `v1` only did CPU.

| Field | Meaning |
|---|---|
| `minReplicas` | never scale below (default 1) |
| `maxReplicas` | never scale above |
| `averageUtilization` | target % of the Pods' **requests**, averaged over all Pods |

Utilization is a percentage of the **request**, not the limit. With `requests.cpu: 200m` and `averageUtilization: 50`, the target is 100m average per Pod. Desired replicas ≈ `ceil(current × currentUtilization / target)`. Example: 4 Pods at 80% against a 50% target → `4 × 80/50 = 6.4` → 7.

##### Create it

Imperative:

```bash
kubectl autoscale deployment <name> --min=2 --max=10 --cpu=50%
kubectl get hpa
kubectl describe hpa <name>
```

Declarative:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: web-hpa
  namespace: demo
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: web
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50
```

Memory target (needs `requests.memory` on the Pods):

```yaml
  metrics:
  - type: Resource
    resource:
      name: memory
      target:
        type: AverageValue
        averageValue: 200Mi
```

Stretch: tune speed with `behavior`:

```yaml
spec:
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 60   # default 300
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
    scaleUp:
      stabilizationWindowSeconds: 0    # default 0
      policies:
      - type: Pods
        value: 4
        periodSeconds: 60
```

##### Gotchas

- No `resources.requests.cpu` on the containers → no denominator → `TARGETS` shows `<unknown>/50%`.
- `<unknown>` also shows for the first 30–60 s while metrics-server collects data.
- If you `kubectl scale` a Deployment an HPA manages, the HPA overrides you on a later sync.
- The target must support the `/scale` subresource: Deployment, StatefulSet and ReplicaSet do. A **DaemonSet does not**, so you can't autoscale one.
- Several metrics in one HPA don't average. Each gives a desired replica count, and the **largest** wins.
- Scale-down waits for a stabilization window (default 5 min) to avoid flapping. Scale-up has none by default.
- Besides `Resource`, v2 has `Pods`, `Object` and `External` metric types. They need a metrics adapter. Just recognize them. You only need to write `Resource` fluently.

**Read:** [Horizontal Pod Autoscaling](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/) · [HPA walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/) · [Resource metrics pipeline](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)

### Day 20 — Container images: build, ship, run ⏱️ ~2h

Practice: [practice-day20.md](practice-day20.md)

"Define, build and modify container images" is on the exam; the exam hosts have both `docker` and `podman`, use either. The exam task was: build an image with a given tag and export it. Build an image, move it around (save/load, export/import), push it to a registry, run and debug it. Commands use `podman`; with Docker swap the binary name.

##### Docker vs Podman

`podman` is a near drop-in replacement for `docker`: same subcommands, same Dockerfile syntax. Swap the binary name and everything below works with either.

| Tool | Job |
|---|---|
| Podman | runs and manages containers, and builds images |
| Buildah | builds images (`podman build` uses it under the hood) |
| Skopeo | copies, inspects and signs images across registries without running them |

Podman has no daemon. `podman run` starts the container as your own user, and "root" inside it maps to an unprivileged UID outside. So a compromised container is not host root, and `podman ps` shows only your containers.

```bash
podman build -t myapp:1.0 .
podman images
podman run -d --name test -p 8080:80 myapp:1.0
podman logs test
podman exec -it test sh
```

##### Images

An image is a stack of read-only layers. `RUN`, `COPY` and `ADD` each create one, cached by content. `podman image tree <image>` shows them. Images follow the OCI spec, which is why one built with Podman runs under `containerd` in your kind nodes.

Three ways to name an image:

| Name | Example | Property |
|---|---|---|
| tag | `myapp:1.0` | mutable, can be moved to other content |
| digest | `myapp@sha256:abc…` | immutable, always the same bytes |
| image ID | short local hash | CLI convenience only |

##### Dockerfile instructions

| Instruction | Purpose |
|---|---|
| `FROM` | base image (first line; multi-stage has several) |
| `RUN` | run a command at **build** time, commit a layer |
| `COPY` / `ADD` | copy files in. Prefer `COPY`. `ADD` also unpacks tarballs and fetches URLs |
| `WORKDIR` | working directory for later instructions |
| `ENV` | variable baked into the image |
| `ARG` | build-time variable (`--build-arg`), gone at runtime unless copied into `ENV` |
| `EXPOSE` | documentation only. `-p` at run time publishes the port |
| `USER` | drop root |
| `LABEL` | metadata, visible in `podman inspect` |
| `ENTRYPOINT` / `CMD` | `ENTRYPOINT` is the fixed executable, `CMD` its default args |

`ENTRYPOINT`/`CMD` is the same split as a Pod's `command`/`args` on Day 2: `command` overrides `ENTRYPOINT`, `args` overrides `CMD`.

##### Build cache and layer order

A changed layer invalidates every layer after it. Put rarely-changing steps first and your code last:
```Dockerfile
FROM busybox:1.36
WORKDIR /app
COPY libs/ ./libs/          # rarely changes
RUN find libs -type f -exec md5sum {} \; > libs.sum   # cached unless libs/ changes
COPY app.sh .                # changes every commit, so last
CMD ["sh", "app.sh"]
```
`.dockerignore` (same syntax as `.gitignore`) keeps `.git/` and similar out of the build context. Chaining commands with `&&` in one `RUN` makes one layer, and a smaller image if you clean up in that same `RUN`.

##### Multi-stage builds

Build in one stage, copy only the artifact into a slim runtime stage. Compilers and source never reach the final image. The pattern matters, not the language:
```Dockerfile
FROM alpine:3.20 AS builder
WORKDIR /src
COPY . .
RUN cat header.txt body.txt footer.txt > index.html   # any "build step"

FROM nginx:alpine
COPY --from=builder /src/index.html /usr/share/nginx/html/index.html
```
`--from` can also name another image, not just an earlier stage. `podman build --target <stage>` stops at that stage, which is useful for debugging the builder.

##### Tag and push

```bash
podman tag myapp:1.0 myregistry.example.com/myapp:1.0
podman push myregistry.example.com/myapp:1.0
```

**Gotchas**
- No tag means `:latest`. It's just a tag, nothing makes it the newest. Avoid it in real deployments.
- No registry hostname usually means `docker.io/library/…`. Write the full path when you use a local registry.
- Broken Dockerfile? Check instruction order first (`WORKDIR` too late, `COPY` before the cache-sensitive step, wrong `FROM` tag). A broken Dockerfile can still **build** cleanly and fail only at runtime.
- `EXPOSE` does not publish anything.

To run an image you built inside your kind cluster, push it to the local registry from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md) (see Y3).

##### Move images and containers around

| Need | Command | Notes |
|---|---|---|
| Image to a tar file | `podman save -o app.tar app:1.0` | keeps layers, tags and history. Add `--format oci-archive` for OCI layout |
| Load that tar | `podman load -i app.tar` | restores the image with its tags |
| Container filesystem to a tar | `podman export -o fs.tar <container>` | flat filesystem only: **no** layers, tags, `CMD`, `ENV` |
| Import such a tar as an image | `podman import fs.tar app:flat` | add `--change 'CMD ["sh"]'` to set metadata again |
| Snapshot a container as an image | `podman commit <container> app:snap` | quick and dirty, not reproducible, prefer a Dockerfile |
| Copy between registries without pulling | `skopeo copy docker://src docker://dst` | |

`save`/`load` work on **images**, `export`/`import` on **containers**. Mixing them up is the classic mistake. `docker save | ssh host docker load` moves an image to a machine without a registry.

##### Registry: login, push, pull

```bash
podman login registry.example.com          # stores creds in ${XDG_RUNTIME_DIR}/containers/auth.json (docker: ~/.docker/config.json)
podman tag app:1.0 registry.example.com/team/app:1.0
podman push registry.example.com/team/app:1.0
podman pull registry.example.com/team/app:1.0
podman logout registry.example.com
```

- A local registry on `localhost:5001` without TLS needs `--tls-verify=false` (podman) or an `insecure-registries` entry (docker).
- Pushing the same image under two tags is free: the layers are shared.
- Pin by digest in deployments: `podman inspect --format '{{.Digest}}' <image>` or `podman push --digestfile f`.

##### Run and debug

```bash
podman run -d --name web -p 8080:80 -e MODE=prod -v $PWD/data:/data:Z --restart=on-failure app:1.0
podman ps -a                        # -a shows exited containers too
podman logs -f --tail 50 web
podman exec -it web sh
podman inspect web --format '{{.State.ExitCode}} {{.State.Error}}'
podman run --rm -it --entrypoint sh app:1.0     # bypass a broken ENTRYPOINT/CMD
podman cp web:/etc/nginx/nginx.conf .
podman stats --no-stream
```

Container exits immediately? `podman logs` first, then `podman run --rm -it --entrypoint sh <image>` and run the command by hand. `:Z` on a bind mount is SELinux relabeling (Linux hosts), ignore on macOS.

##### Cleanup

```bash
podman rm -f $(podman ps -aq)
podman image prune -a        # unused images
podman system df             # what takes space
podman system prune --volumes
```

##### Quick reference

```bash
podman build -t <name>:<tag> .
podman build -t <name>:<tag> -f <path-to-dockerfile> <context-dir>
podman images
podman image tree <name>:<tag>
podman history <name>:<tag>        # layer-by-layer size
podman tag <name>:<tag> <registry>/<repo>:<tag>
podman push <registry>/<repo>:<tag>
podman run -d --name t -p 8080:80 <name>:<tag>
podman logs t
podman exec -it t sh
podman save -o <name>.tar <name>:<tag> && podman load -i <name>.tar
podman export -o fs.tar <container> && podman import fs.tar <name>:<tag>
```

**Read:** [Images](https://kubernetes.io/docs/concepts/containers/images/) · [Podman docs](https://docs.podman.io/) · [Dockerfile reference](https://docs.docker.com/reference/dockerfile/) · [OCI Image Format Spec](https://github.com/opencontainers/image-spec)

## Prereqs this week

- **Ingress (Day 16):** the ingress-nginx controller from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md). Confirm: `k get pods -n ingress-nginx`.
- **Gateway API (Day 16):** the Gateway API CRDs + a Gateway controller. Easiest on a Killercoda Gateway scenario; the manifests are what you write; a missing controller only means they cannot be tested end to end.
- **NetworkPolicies (Day 17):** a **policy-enforcing CNI** — the `netpol` kind cluster with Calico ([assets/day-17/](assets/day-17/README.md), `./setup-netpol.sh create`; context `kind-netpol`), or a Killercoda scenario. Plain kind's default CNI does not enforce NetworkPolicy, so you'd get false passes.

## Self-check

Without notes you can: write a fan-out + TLS Ingress (remembering `pathType`); express a weighted split and a header match as a Gateway `HTTPRoute`; build a default-deny NetworkPolicy and the all-important DNS-egress allowance, and explain AND vs OR selectors (one `from` item vs two); apply a CRD with a validating schema and create/inspect its CRs; and grant least-privilege RBAC (Role/ClusterRole) verified with `auth can-i --as`, plus the Quota↔LimitRange interaction. Re-drill anything shaky — then work through [weekx/](../weekx/README.md).
