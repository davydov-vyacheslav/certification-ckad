# Complex Tasks

The final stage of the program, after Day 20. Two sets of 18 multi-step tasks, one per topic (Day 2..Day 19), written in the style we expect from killer.sh: realistic scenario, exact namespace and names, weight, time budget, **Verify** block. Each task is 15–20 min and mixes its topic with one or two neighbours.

| Set | Flavour | File |
|---|---|---|
| 1 | **Build**: create from scratch to a spec (namespaces `ct1-*`) | [complex-tasks-1.md](complex-tasks-1.md) |
| 2 | **Fix / debug / migrate**: broken or legacy start state (namespaces `ct2-*`) | [complex-tasks-2.md](complex-tasks-2.md) |

Each set is ~5–6 h in total: split it over several sessions (3–4 tasks per session). Rules: self-time every task, only kubernetes.io/docs and helm.sh/docs, attempt everything (partial credit), no hints. There are **no separate solutions** for these sets: the **Verify** block of each task is the answer key, so grade yourself (or let the mentor grade you) against it.

The NetworkPolicy task needs a policy-enforcing CNI. Prereq: the Calico `netpol` kind cluster: run `week4/assets/day-17/setup-netpol.sh create` when you reach that task (it ends with `PASS` when policies are really enforced; a mentor can run and check it for you) and `setup-netpol.sh delete` afterwards. Context: `kind-netpol`.

## Working rules

- **Context first.** Run the `kubectl config use-context ...` line at the top of every task before anything else. The right solution on the wrong cluster scores zero.
- **Namespace next.** Add `-n X` to every command, or `k config set-context --current --namespace=X` once.
- **Generate, don't hand-write.** `k run` / `k create` with `$do`, redirect to a file, edit only what's needed, apply. Use `k explain` for field shapes. Mutable things: `set image`, `scale`, `edit`, `patch`. Immutable things (Pod image, PVC class): delete and recreate.
- **Verify after every task** (`get`, `describe`, `get endpoints`, `exec ... -- ...`, `curl`). A task that only looks done scores half.
- **Time-box.** Overrun the budget: flag it, move on, come back at the end. Leave ~10 minutes to re-verify earlier tasks (rollout finished? PVC bound?).
- **Attempt everything.** Partial credit is real; don't leave a half-written YAML un-applied.

