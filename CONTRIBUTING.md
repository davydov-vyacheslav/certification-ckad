# Contributing

Anyone may **use** this course: the material is open (see [LICENSE](LICENSE): CC BY-SA 4.0 for the text, MIT for scripts and manifests).

Anyone may **contribute**, with one condition that keeps the quality honest: **first take the program with the mentor**, then improve it. The best contributions come from people who have felt where a task is unclear, a Verify is wrong, or the methodology breaks down. Ideally you have also taken the exam, but finishing the program is the minimum.

---

## How to become a contributor

1. Go through the program with the AI mentor ([AGENT.md](AGENT.md); a free local setup is in [local-llm/](local-llm/README.md)): Day 0 to Day 20, then at least one `weekx` set.
2. While you study, note what hurt: a task whose Verify passes a wrong answer or fails a right one, a Setup block that does not work on your cluster, a hint ladder step that did not help, a topic the exam asked about that the course did not cover.
3. At the end, ask the mentor for the **feedback and contribution** step ([AGENT.md](AGENT.md#feedback-and-contribution)): it helps you turn your notes into a pull request.

---

## What to contribute

**Tasks**
- Fix a wrong or unclear task, Verify, Setup or cleanup line.
- Add tasks for a gap you hit (as a `K<n>` task in the matching `practice-dayNN.md`, in its colour group) or a new complex task for `weekx`.
- Fix assets in `weekN/assets/` that do not behave as the task says.

**Methodology**
- Improve the mentor rules ([AGENT.md](AGENT.md)): hint ladder, task presentation format, grading, pacing, student notes.
- Improve [local-llm/](local-llm/README.md): models you tested (say hardware and results), better small-model prompts.
- Update [exam-guide.md](exam-guide.md) and [ROADMAP.md](ROADMAP.md) when the exam changes (curriculum, Kubernetes version, rules, environment). Say where the information comes from.

**Not accepted**
- **Real exam questions or anything covered by the exam agreement.** Describe topics and formats, never the actual tasks. The same goes for killer.sh task text.
- Personal notes, progress, scores, or anything that identifies a person.
- Solutions inside the practice files (the mentor derives them; `weekx` Verify blocks are the answer key).
- Copied third-party text without a compatible license.

---

## Rules for a pull request

Keep one topic per pull request and explain *what failed for you* and *what you changed*. For a large change, open an issue first.

Checklist:
- [ ] English; matches the style of the neighbouring files (short tasks, full statements are produced by the mentor).
- [ ] Every task has **Verify** (observable commands and results), a **Setup** block when it starts from a given state, a namespace, and its namespaces/files are in the day's `🧹 Cleanup` line.
- [ ] 🔴, `K` and `weekx` tasks describe how the system must **behave**; they do not name the field, flag or object that solves them (also not in the title or Verify where avoidable).
- [ ] Tasks sit in their colour group (🟢 → 🟡 → 🔴) and ids are unique in the file.
- [ ] You ran the task end to end on a kind cluster (Kubernetes 1.35 or newer; say the version). NetworkPolicy tasks: on the Calico cluster from `week4/assets/day-17`.
- [ ] Links between files work; no personal data; no machine paths.
- [ ] For exam facts: a source or "reported by a candidate", not a guess.

---

## License of contributions

By submitting a contribution you agree to license it under the terms of the repository: CC BY-SA 4.0 for text, MIT for scripts and manifests ([LICENSE](LICENSE)). Do not submit material you do not have the right to share.

---

## Feedback template (what the mentor asks you at the end)

```
Days completed / weekx sets completed:
Cluster and Kubernetes version:
Exam taken (month, pass/fail, optional):
Tasks that were wrong or unclear (day, id, what happened):
Topics missing or too thin:
Methodology that helped / got in the way:
Exam changes noticed (curriculum, environment, rules), with source:
Models tried locally (name, size, hardware, result):
```
