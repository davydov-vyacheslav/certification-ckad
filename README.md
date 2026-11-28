# CKAD Preparation: 20-Day Program

A structured, task-based study program for the **Certified Kubernetes Application Developer (CKAD)** exam (2026 curriculum, Kubernetes v1.37; the features used here work on 1.35+).

**Built for mentoring.** The program is designed to be run with an AI mentor (an assistant reading [AGENT.md](AGENT.md); Claude Code, or a free local model via [local-llm/](local-llm/README.md)): the mentor hands out tasks in full exam format, checks your cluster state, gives hints on a ladder and writes solutions when you need them. You can also work alone from the practice files, but the mentor is the intended way.

**Format:** each day has a theory read (in the week's `README.md`) and a per-day practice file (`practice-dayNN.md`) with every task for that day grouped by tier: 🟢 Basic → 🟡 Certification → 🔴 Stretch. Tasks are short on purpose; the mentor expands them into full exam statements.
**Pace:** ~2 hours/day, 40 hours total.
**Exam:** 2-hour performance-based, pass mark 66%. See [ROADMAP.md](ROADMAP.md#exam-snapshot-2026) and the practical [exam-guide.md](exam-guide.md) (booking, room check, what the exam is like).

---

## Repository Structure

```
./
├── README.md  ROADMAP.md  AGENT.md  references.md   ← overview, schedule/gaps, mentor rules, links
├── exam-guide.md ← booking, room check, proctoring, the exam interface and hosts (from a student who passed)
├── week0/        ← before Day 1: 1-vim, 2-shell, 3-cluster-setup-local (README.md theory + practice.md per folder)
├── week1–4/      ← Days 1–20: README.md (theory per day) + practice-dayNN.md (+ assets/ input manifests)
├── weekx/        ← after Day 20: complex-tasks-1/2, 18 killer.sh-style multi-step tasks per set (the Verify blocks are the answer key)
├── local-llm/    ← run the course with a free local model (Ollama): setup guide + compact mentor prompt
└── LICENSE  NOTICE  CONTRIBUTING.md  ← CC BY-SA 4.0 (text) + MIT (code); how to contribute
```

Personal notes (progress, mistakes) are kept by the mentor in a gitignored `private/` folder, never in the repository.

---

## Quick Start

1. **Day 0:** work through [week0/](week0/README.md) in order: vim, the shell toolbox, then your `kind` cluster and the kubectl speed kit.
2. **Check the roadmap:** [ROADMAP.md](ROADMAP.md): exam snapshot, domain weights, schedule, gap topics. Environments (kind, Killercoda, killer.sh) and exam-allowed docs: [references.md](references.md).
3. **Start the mentor:** open this repository in an AI coding assistant (Claude Code) and tell it to follow [AGENT.md](AGENT.md). No paid assistant? Use a free local model: [local-llm/README.md](local-llm/README.md). Agree on the language of the sessions first.
4. **Study:** per day, read that day's theory section, then work the practice file, and ask the mentor for hints only after attempting.

---

## Schedule

Four weeks, 20 days. Themes, domain weights, gap topics and the study path: [ROADMAP.md](ROADMAP.md).

| Day | Topic | Domain | Material |
|-----|-------|--------|----------|
| 0 | Environment: vim, shell toolbox, cluster setup, kubectl speed kit | (foundation) | [week0](week0/README.md) |
| 1 | Environment + kubectl fluency | (foundation) | [theory](week1/README.md) · [practice](week1/practice-day01.md) |
| 2 | Pods I: create, inspect, debug | Design & Build | [theory](week1/README.md) · [practice](week1/practice-day02.md) |
| 3 | Pods II: resources, init containers, QoS | Design & Build / Config | [theory](week1/README.md) · [practice](week1/practice-day03.md) |
| 4 | Multi-container patterns (incl. native sidecars) | Design & Build | [theory](week1/README.md) · [practice](week1/practice-day04.md) |
| 5 | Workloads + labels/selectors/annotations | Design & Build | [theory](week1/README.md) · [practice](week1/practice-day05.md) |
| 6 | ConfigMaps | Config & Security | [theory](week2/README.md) · [practice](week2/practice-day06.md) |
| 7 | Secrets + ServiceAccounts | Config & Security | [theory](week2/README.md) · [practice](week2/practice-day07.md) |
| 8 | SecurityContext + capabilities | Config & Security | [theory](week2/README.md) · [practice](week2/practice-day08.md) |
| 9 | Deployments: rollouts & rollbacks | Deployment | [theory](week2/README.md) · [practice](week2/practice-day09.md) |
| 10 | Strategies (blue-green/canary) + Jobs/CronJobs | Deployment | [theory](week2/README.md) · [practice](week2/practice-day10.md) |
| 11 | Volumes & persistence (PV/PVC) | Design & Build | [theory](week3/README.md) · [practice](week3/practice-day11.md) |
| 12 | Helm & Kustomize | Deployment | [theory](week3/README.md) · [practice](week3/practice-day12.md) |
| 13 | Probes (liveness/readiness/startup) | Observability | [theory](week3/README.md) · [practice](week3/practice-day13.md) |
| 14 | Logs, events, debug, API deprecations | Observability | [theory](week3/README.md) · [practice](week3/practice-day14.md) |
| 15 | Services (ClusterIP/NodePort/headless) | Services & Networking | [theory](week3/README.md) · [practice](week3/practice-day15.md) |
| 16 | Ingress + Gateway API | Services & Networking | [theory](week4/README.md) · [practice](week4/practice-day16.md) |
| 17 | NetworkPolicies | Services & Networking | [theory](week4/README.md) · [practice](week4/practice-day17.md) |
| 18 | CRDs & RBAC/auth | Config & Security | [theory](week4/README.md) · [practice](week4/practice-day18.md) |
| 19 | Quotas, LimitRanges & HPA | Config & Security / Deployment | [theory](week4/README.md) · [practice](week4/practice-day19.md) |
| 20 | Container images: build, save/export, push, run (Docker/Podman) | Design & Build | [theory](week4/README.md) · [practice](week4/practice-day20.md) |
| after 20 | **Complex tasks 1 and 2** (18 tasks each, 15–20 min per task) | All | [weekx](weekx/README.md) |

---

## Task Difficulty Legend

| Marker | Level | Time budget | Standard |
|--------|-------|-------------|----------|
| 🟢 | Basic | 5–15 min | Single command or one-field YAML. Must be instant reflex by Week 2. |
| 🟡 | Certification | 25–40 min | Exam-realistic scenario; partial-credit style. |
| 🔴 | Over-certification | 40–60 min | Multi-step, debugging, newer APIs. Builds margin. Skip on time-pressed days. |

Tasks marked `K<n>` are extra tasks mixed into the day's tiers by colour.

**Rules:** each task states its own **Verify** line up front, so you know what "done" looks like before you start. Attempt first, then review with the mentor. Type, don't copy-paste. Always run the verify step. Clean up between days so resources don't collide.

---

## Weekly Check

| Week | Done when... |
|------|-------------|
| 1 | Days 1–5 🟢🟡 complete; the 🟢 tier of any `practice-day0N.md` takes under 5 min |
| 2 | Days 6–10 🟢🟡 complete; can write a Secret mount from scratch |
| 3 | Days 11–15 🟢🟡 complete; can debug a crashlooping pod cold |
| 4 | Days 16–20 🟢🟡 complete |
| after 4 | Both [weekx](weekx/README.md) sets each ≥ 66% inside the time budget |

---

## License and Contributing

Free to use: the text is [CC BY-SA 4.0](LICENSE-CC-BY-SA-4.0.txt), scripts and manifests are MIT (see [LICENSE](LICENSE) and [NOTICE](NOTICE)). Contributions are welcome after you have taken the program with the mentor: see [CONTRIBUTING.md](CONTRIBUTING.md).

