# CKAD Preparation — Roadmap & Gap Analysis

> Navigation hub for the 20-day program. Read this first; then work through [`week0/`](week0/README.md) (vim, shell, cluster setup, kubectl speed kit) before Day 1.

---

## Exam Snapshot (2026)

| Item | Value |
|------|-------|
| Kubernetes version | 1.37 (curriculum v1.37; features used in this program work on 1.35+) |
| Duration | 2 hours |
| Tasks | ~15–20 hands-on (17 in one reported attempt), each on its own ssh host (reported) |
| Pass mark | 66% (partial credit applies) |
| Allowed docs | kubernetes.io/docs, helm.sh/docs |
| Retake | 1 free retake included (the purchase includes two registrations) |
| Simulator | killer.sh (2 sessions, included with registration) |
| Hosts | reported by one candidate: `k` + completion, `vim`, `yq`; both `docker` and `podman` installed |
| Logistics | see [exam-guide.md](exam-guide.md) (booking, room check, proctoring, interface) |

---

## Domain Weights

| Domain | Weight | Covered in |
|--------|--------|------------|
| Application Environment, Configuration & Security | 25% | Week 2 (Days 6–8), Week 4 (Days 18–19) |
| Application Design & Build | 20% | Day 0 (prereq), Week 1 (Days 2–5), Week 3 Day 11 |
| Application Deployment | 20% | Week 2 (Days 9–10), Week 3 Day 12, Week 4 Day 19 (HPA) |
| Services & Networking | 20% | Week 3 Day 15, Week 4 (Days 16–17) |
| Application Observability & Maintenance | 15% | Week 3 (Days 13–14) |

---

## 4-Week Schedule

| Week | Days | Theme | Key Topics |
|------|------|-------|------------|
| **1** | 1–5 | Foundations & Core Building Blocks | kubectl speed kit, Pods, init containers, multi-container patterns, Deployments, labels/selectors |
| **2** | 6–10 | Config, Security & Deployment | ConfigMaps, Secrets, ServiceAccounts, SecurityContext, rollouts, blue-green/canary, Jobs/CronJobs |
| **3** | 11–15 | Storage, Packaging, Observability | PV/PVC, Helm, Kustomize, probes, logs, debug, API deprecations, Services |
| **4** | 16–20 | Networking, Security Extensions & Container Images | Ingress, Gateway API, NetworkPolicies, CRDs/RBAC, quotas/HPA, container images (Docker/Podman) |
| **after 4** | `weekx/` | Complex tasks | **2× sets of 18 killer.sh-style tasks**, one per topic |

Day 0 (vim, shell toolbox, cluster setup, kubectl speed kit) isn't a numbered week — it lives in [`week0/`](week0/README.md) (`1-vim`, `2-shell`, `3-cluster-setup-local`), which you work through once, before Day 1. Container images (a curriculum item) are Day 20 (`week4/practice-day20.md`).

---

## Gap Analysis vs 2026 Curriculum

These topics appear on the 2026 CKAD exam but have thin or no coverage in the main curriculum. Patch them **before** the complex task sets. (Container image building is Day 20, `week4/practice-day20.md`.)

The final stage is the two [weekx/](weekx/README.md) sets; HPA and quotas are Day 19, and PSA has a task in each set.

Gap topics are embedded in the day where they fit (HPA: theory in `week4/README.md` Day 19, tasks HPA.1–HPA.3 in `week4/practice-day19.md`).

### ⚠️ Thin: StatefulSet storage (`volumeClaimTemplates`)
- **Domain:** Application Design & Build (20%) / Storage
- **Current state:** StatefulSet itself is covered (Day 15, headless Service + DNS), but `volumeClaimTemplates` — the CKAD-unique per-replica storage pattern flagged in `references.md`'s CKA-vs-CKAD table — has hands-on coverage in Day 15 task R1 and is mentioned in the Day 11 theory (week3/README.md).
- **Quick check:** confirm you can explain why each StatefulSet replica gets its own PVC (`<name>-<sts>-<ordinal>`) and why updating the pod template doesn't auto-restart existing pods (unlike a Deployment).

### ✅ Covered: HPA (Horizontal Pod Autoscaler)
- **Domain:** Application Deployment (20%)
- **Why it matters:** Not named in the official CKAD v1.37 curriculum PDF (candidate reports only, unverified); tests `kubectl autoscale`, HPA v2 resource/custom targets, and metrics-server dependency.
- **Where to study:** `week4/README.md` Day 19 (theory) + `week4/practice-day19.md` (HPA.1–HPA.3).
- **Slot:** Day 19 (alongside quotas & limits). Needs metrics-server (`kubectl top nodes` must work).

### ⚠️ Thin: Pod Security Admission (PSA)
- **Domain:** App Environment, Config & Security (25%)
- **Current state:** Day 8 practice builds the `restricted` Pod shape (non-root, seccomp, dropped capabilities) but has no task on the namespace labels themselves; AppArmor is absent. The labels are practised in each [weekx](weekx/README.md) set (Set 1 T7, Set 2 Task 7).
- **What the exam tests:** setting `pod-security.kubernetes.io/enforce`, `warn`, `audit` labels on namespaces; understanding the three Pod Security Standards (`privileged`, `baseline`, `restricted`).
- **Where to study:** Day 8 theory (`week2/README.md`) and `week2/practice-day08.md`, then the weekx task in each set.
- **Quick patch:** read the [PSA docs](https://kubernetes.io/docs/concepts/security/pod-security-admission/) and, if you want more reps before weekx, label a throwaway namespace with `enforce=restricted` and try to run a plain Pod in it.

### ❌ Missing: TopologySpreadConstraints
- **Domain:** App Design & Build (20%)
- **What it tests:** spreading pods across zones/nodes using `topologyKey` and `maxSkew`.
- **Quick patch:** 20-min drill after Day 5; `kubectl explain pod.spec.topologySpreadConstraints`.

### ⚠️ Thin: PodDisruptionBudgets (PDB)
- **Domain:** App Deployment (20%)
- **What it tests:** `kubectl create pdb`, `minAvailable`, `maxUnavailable`.
- **Where to practise:** `week2/practice-day10.md` K2 (create), `weekx` Set 2 T13 (API-version migration).

### ⚠️ Version
- The exam runs **Kubernetes v1.37**. The practice files use features available since 1.35, and the kind node version is not pinned (only the `netpol` cluster pins `kindest/node:v1.37.0`). Check what your cluster runs with `kubectl version` (the `--short` flag was removed in kubectl 1.28).

### ✅ Curriculum check
- Curriculum checked against [`cncf/curriculum/ckad`](https://github.com/cncf/curriculum/tree/master/ckad): domain weights 20/20/15/25/20%. NetworkPolicy AND/OR semantics, the DNS-egress trap, QoS defaults, ResourceQuota vs LimitRange, `get all` limitations, probe timing, `ttlSecondsAfterFinished` and StatefulSet rollout behavior are folded into the relevant days.

---

## What's Well Covered

- All 5 CKAD domains with weighted day allocation
- Define/build/modify container images — Dockerfile, Docker/Podman build & tag, multi-stage builds (Day 20, `week4/practice-day20.md`)
- Native sidecars (`initContainers` with `restartPolicy: Always`, Beta in 1.29, GA in 1.33)
- Gateway API (GatewayClass / Gateway / HTTPRoute)
- Helm chart inspection, upgrade, rollback
- Kustomize patches
- Full RBAC (Role, ClusterRole, RoleBinding, ServiceAccount)
- ResourceQuotas and LimitRanges
- 2 sets of complex killer.sh-style tasks, 18 each ([weekx/](weekx/README.md))

---

## Recommended Study Path

```
Day 0:   week0/1-vim/ → week0/2-shell/ → week0/3-cluster-setup-local/
Day 1:   week1/README.md Day 1 → week1/practice-day01.md
...
Day 5:   week1/README.md Day 5 → week1/practice-day05.md
Day 10:  week2/README.md Day 10 → week2/practice-day10.md
Day 15:  week3/README.md Day 15 → week3/practice-day15.md
         → patch PSA + TopologySpread  ← 30 min before week 4
Day 18:  week4/README.md + practice-day18.md (CRDs, RBAC)
Day 19:  practice-day19.md (quotas, LimitRanges, HPA)
Day 20:  week4/practice-day20.md (container images: build, ship, run)
Then:    weekx/complex-tasks-1.md, complex-tasks-2.md
```

---

## Resources

Environments, exam-allowed docs, tool setup and a CKA vs CKAD comparison: [references.md](references.md). Day-by-day index, difficulty legend and weekly done-when criteria: [README.md](README.md). Personal progress is kept by the mentor outside the repository.
