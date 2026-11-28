# CKAD References

All links useful for CKAD preparation, grouped by when you need them.

---

## Exam-Allowed Docs (bookmark these on Day 1)

These are the **only** tabs permitted during the exam. Practice finding things there now — knowing where the copy-pasteable snippets live saves minutes.

| Resource | URL | What to find there |
|----------|-----|--------------------|
| Kubernetes docs | https://kubernetes.io/docs/ | Concepts, Tasks, API reference |
| kubectl Cheat Sheet | https://kubernetes.io/docs/reference/kubectl/cheatsheet/ | Imperative commands, output formats |
| Helm docs | https://helm.sh/docs/ | `helm install`, `upgrade`, `rollback`, chart structure |

---

## Registration & Curriculum

| Resource | URL | Notes |
|----------|-----|-------|
| CNCF CKAD certification | https://www.cncf.io/training/certification/ckad/ | Registration, curriculum PDF, exam handbook |
| Official curriculum source (GitHub) | https://github.com/cncf/curriculum/tree/master/ckad | Ground truth for domain names/weights — check here first if a third-party blog's numbers look off |
| KodeKloud — CKA vs CKAD | https://github.com/kodekloudhub/community-faq/blob/main/docs/cka-vs-ckad.md | Side-by-side topic coverage table (see summary below) |

---

## Study Environment

Two environments, used in parallel. kind setup: [week0/3-cluster-setup-local/](week0/3-cluster-setup-local/README.md).

| Environment | Role |
|-------------|------|
| **kind** (local) | Daily driver — free, disposable, multi-node. Full CNI/ingress/storage control. |
| **Killercoda** (browser) | No-setup cloud cluster. Use on travel days or to validate kind-agnostic solutions. |
| **killer.sh** (exam simulator) | Included free with exam registration (2 sessions). Use after (or alongside) the weekx sets. |

---

## Practice Environments

| Resource | URL | When to use |
|----------|-----|-------------|
| killer.sh | https://killer.sh/ | Final-stage simulator — closest to the real exam; 2 sessions free with registration |
| Killercoda playground | https://killercoda.com/playgrounds/scenario/kubernetes | Free login (GitHub/Google) → fresh multi-node cluster in the browser with `kubectl` ready, no setup. Use whenever you can't reach your laptop, to validate a solution isn't accidentally kind-specific, or for Day 17 NetworkPolicy (ships a policy-enforcing CNI, unlike plain kind). **Sessions are ephemeral** — they expire after ~1 hour of inactivity, don't store anything you need long-term there. |
| Killercoda CKAD scenarios | https://killercoda.com/ (search "CKAD") | Guided scenario collections for spaced repetition |
| CKAD-exercises (dgkanatsios) | https://github.com/dgkanatsios/CKAD-exercises | Actively maintained community exercise bank, organized by an older 8-domain split — still a good extra drill source, especially `j.podman.md` (image building) and `i.crd.md` |
| kubebyexample.com | https://kubebyexample.com/ | Red Hat's interactive, browser-based Kubernetes tutorials — good alternative practice format |

---

## Optional Extra Material (not part of the plan)

Purely for the curious. The 4-week plan does **not** depend on anything below and no day or task references it. These are community resources, not the CNCF source of truth: contents may lag behind the exam's Kubernetes version (check the version in the curriculum first) and were not reviewed against the curriculum. Availability and quality of the hosted content were not verified.

| Resource | URL | What it is |
|----------|-----|------------|
| TechWorld with Nana — Kubernetes CKAD course (YouTube) | https://www.youtube.com/watch?v=1jMR4cHBwZE | Free video course (~5 h) aimed at CKAD topics, explained visually; useful as a passive refresher on concepts, not as a replacement for hands-on practice |
| FreeCodeCamp — Kubernetes Full Course (YouTube) | https://www.youtube.com/watch?v=d6WC5n9G_sM | General Kubernetes course for beginner to intermediate level; broader than CKAD |
| ViktorUJ/cks | https://github.com/ViktorUJ/cks | Open-source platform with practice environments and tasks for the Kubernetes exams (CKA, CKS, CKAD, ICA); actively maintained at the time of writing |
| natrontech/kubelab | https://github.com/natrontech/kubelab | Open-source hands-on Kubernetes labs ("learn through practice") |
| Play with Kubernetes | https://labs.play-with-k8s.com/ | Browser-based Kubernetes playground (Docker-run); the site loads, but whether the sandbox itself works was not checked. Sessions are temporary |

---

## Tool Setup

| Resource | URL | Used in |
|----------|-----|---------|
| kind quick start | https://kind.sigs.k8s.io/docs/user/quick-start/ | [week0/3-cluster-setup-local/](week0/3-cluster-setup-local/README.md) |
| Calico (for NetworkPolicy) | https://docs.tigera.io/calico/latest/getting-started/kubernetes/quickstart | [week4/assets/day-17/](week4/assets/day-17/README.md) (the `netpol` cluster) |

---

## Official Kubernetes Docs — by Topic

Per-day links live in the **Read:** line of each day's section: [week1](week1/README.md) · [week2](week2/README.md) · [week3](week3/README.md) · [week4](week4/README.md) · [week0/1-vim](week0/1-vim/README.md) · [week0/2-shell](week0/2-shell/README.md) · [HPA (week4 Day 19)](week4/README.md).

---

## CKA vs CKAD — What's Unique to CKAD

Source: [KodeKloud community FAQ](https://github.com/kodekloudhub/community-faq/blob/main/docs/cka-vs-ckad.md)

CKAD-only topics (not tested in CKA) — make sure these are solid:

| Area | CKAD-only topics |
|------|-----------------|
| Build | Define/build/modify container images (Dockerfile, Docker/Podman/Buildah) — see [week4/README.md, Day 20](week4/README.md), Day 20 |
| Workloads | StatefulSet, Job, CronJob, Headless Service |
| Scheduling | Deployment Strategies (blue-green, canary) |
| Storage | VolumeClaimTemplate |
| Security | API groups, API versions, API deprecations |
| Observability | Liveness/Readiness/Startup probes |

Topics shared with CKA (covered in both):

| Area | Shared topics |
|------|--------------|
| Workloads | Pod, ReplicaSet, Deployment, Service, Ingress, Multi-container Pods, Init Containers |
| Configuration | Secret, ConfigMap, Env Vars, Command/Args, SecurityContext, Resource Requests/Limits |
| Scheduling | Labels & Selectors, Annotations, Node Selectors, Taints & Tolerations, Affinity/Anti-Affinity, Rolling Updates, Helm |
| Storage | PersistentVolume, PersistentVolumeClaim, EmptyDir, StorageClass (using) |
| Security | ServiceAccount, Role, RoleBinding, ClusterRole, ClusterRoleBinding, NetworkPolicy, KUBECONFIG, Admission Controllers, CRDs |
| Observability | Logging, Monitoring |

> **CKA-only (skip for CKAD):** Cluster install/upgrade, etcd backup/restore, kube-proxy, CoreDNS internals, CNI/CRI/CSI deep-dive, static pods, multiple schedulers, troubleshooting control plane / worker nodes.
