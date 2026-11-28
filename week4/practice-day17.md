# Day 17 — NetworkPolicies — Practice

> ⚠️ **Prereq:** these tasks need a **policy-enforcing CNI**. If a mentor is present, they run `setup-netpol.sh create` and check it for you; otherwise run it yourself and wait for `PASS`. Use the **`netpol` kind cluster with Calico** ([assets/day-17/](assets/day-17/README.md), `./setup-netpol.sh create`; context `kind-netpol`) **or** a Killercoda scenario. On the default kind cluster, policies apply but are **not enforced** — so you'd see no effect and learn the wrong lesson.
> Script to (re)create that cluster and verify enforcement: [assets/day-17/](assets/day-17/README.md) (`./setup-netpol.sh create`).

## Setup

Run on the policy-enforcing cluster (`kubectl config use-context kind-netpol`):
```bash
# namespaces: secure (G1, Y1, R1), w4c (G2-R4), trusted/other (Y1, Y2, R2)
k create ns secure
k create ns w4c
k create ns trusted && k label ns trusted team=trusted
k create ns other

# w4c: the target and its potential clients
k -n w4c run web     --image=nginx   --labels=app=web
k -n w4c expose pod web --port=80
k -n w4c run client  --image=busybox --labels=app=client  -- sleep 3600
k -n w4c run admin   --image=busybox --labels=app=admin   -- sleep 3600
k -n w4c run monitor --image=busybox --labels=app=monitor -- sleep 3600

# clients in other namespaces (R2)
k -n trusted run client --image=busybox --labels=app=client -- sleep 3600
k -n other   run client --image=busybox --labels=app=client -- sleep 3600

# R1: a stand-in database in secure
k -n secure run db --image=nginx --labels=app=db
k -n secure expose pod db --port=5432 --target-port=80
```
(Tasks G1/Y1 create their own `web`/client pods in `secure`.)

---

## 🟢 G1 — Default-deny all ingress
In namespace `secure`, run a pod `web` (nginx) + Service. Confirm a client pod can reach it. Then apply a **default-deny-all-ingress** policy and confirm the client can no longer reach it.

**Verify:** the first `wget` returns HTML; after the policy, it times out.

## 🟢 G2 — Default-deny ingress (all pods, minimal)
Deny **all** ingress to every pod in `w4c`.

**Verify:** `client` can no longer reach `web`.

## 🟢 G3 — Default-deny everything
Deny all ingress **and** egress in `w4c`.

**Verify:** pods can neither receive nor initiate traffic (including DNS — which breaks name resolution; see Y4).

## 🟢 G4 — Allow ingress from a pod label
Allow ingress to `app=web` **only** from `app=client`.

**Verify:** `client` reaches `web`; a pod without `app=client` times out.

## 🟡 Y1 — Only frontend and trusted-namespace pods may connect
Keep `web` locked down, but **allow ingress on port 80** only from pods labeled `role=frontend` in namespace `secure`, and from any pod in a namespace labeled `team=trusted`.

**Verify:** the `role=frontend` pod and the trusted-namespace pod succeed; an unlabeled pod is blocked.

## 🟡 Y2 — Pods from trusted namespaces can reach web
Allow ingress to `app=web` from any pod in namespaces labelled `team=trusted`.

**Verify:** pods in a `team=trusted` namespace reach `web`; others don't.

## 🟡 Y3 — Client reaches web on port 80 and nothing else
Allow ingress to `app=web` from `app=client` but **only** on TCP 80.

**Verify:** `client` reaches `web:80` but not other ports.

## 🟡 Y4 — web accepts clients and can still resolve names
Let `app=web` receive from `app=client` **and** make DNS queries (the classic "my allow-rule still fails" fix).

**Verify:** `web` resolves names and accepts client traffic.

## 🟡 Y5 — Either of two client kinds may reach web
Allow ingress to `app=web` from `app=client` **OR** from `app=admin` (either, independently).

**Verify:** both `client` and `admin` pods reach `web`.

## 🔴 R1 — Locked down in both directions, yet DNS still works
Lock `web` down: it accepts connections only from pods labelled `role=frontend` on port 80, and may itself only open connections to pods labelled `app=db` on port 5432 — yet name resolution must keep working. Show that DNS works, db is reachable, and any other outgoing traffic is blocked.

**Verify:** DNS resolution succeeds, db is reachable on its port, arbitrary external egress times out.

## 🔴 R2 — Only clients from trusted namespaces
Pods `app=web` must accept connections only from pods labelled `app=client` that run in a namespace labelled `team=trusted`. A `client` pod in any other namespace, or a non-`client` pod in a trusted namespace, must be refused.

**Verify:** only `client` pods *in* a trusted namespace get through.

## 🔴 R3 — Reach a network range except one subnet
Pods `app=web` must be able to connect to addresses in `10.0.0.0/16`, but not to those in the `10.0.5.0/24` part of it.

**Verify:** egress to `10.0.1.x` allowed, to `10.0.5.x` denied.

## 🔴 R4 — Policies are additive
`app=monitor` pods must also be able to reach `web`, while `app=client` pods keep their access. Show that granting the second access took nothing away from the first.

**Verify:** after applying both policies, **both** `client` and `monitor` can reach `web` — the allowed set is the **union**.

---

**🧹 Cleanup:** `k delete ns secure w4c trusted other` and, if you built the Calico cluster, `./setup-netpol.sh delete` (in [assets/day-17/](assets/day-17/README.md)); then `kubectl config use-context kind-ckad` (or reset the Killercoda playground).
