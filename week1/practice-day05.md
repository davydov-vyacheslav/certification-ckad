# Day 5 — Workloads + labels, selectors, annotations

> Theory: [README.md](README.md#day-5--workloads--labels-selectors-annotations)

## 🟢 G1 — Deployment, scale, and the objects it owns
Create a Deployment `front` (image `nginx`, 2 replicas). Show its ReplicaSet and Pods, then scale to 5 and confirm.

**Verify:** `k get rs -l app=front` shows DESIRED 5; five pods `Running`.

## 🟢 G2 — Create & scale a Deployment
Create Deployment `app` (`nginx`, 2 replicas), then scale to 5.

**Verify:** `READY 5/5`.

## 🟢 G3 — Label and select
Label Pod (any) with `env=dev`, then list only pods matching `env=dev`.

**Verify:** `solo` appears in the filtered list.

## 🟢 G4 — Annotate a Deployment
Add annotation `description=frontend service` to Deployment `app`.

**Verify:** prints `frontend service`.

## 🟡 Y1 — Group, filter and tag Pods and a Deployment
Using the `front` deployment's pods: (1) list only pods with `app=front`; (2) add label `env=test` to all of them; (3) show pods that are `env=test`; (4) add an annotation `owner=team-a` to the deployment; (5) remove the `env` label from the pods.

**Verify:** `k get pods --show-labels` (no `env=test` after step 5); `k describe deploy front | grep owner` shows the annotation.

## 🟡 Y2 — A self-healing set of 3 Pods, then resized to 4
Create a ReplicaSet `rs` (`nginx`, 3 replicas, selector `app=rs`) — there's no `kubectl create replicaset`, so write the YAML. Then scale it to 4.

**Verify:** `k -n w1e get rs rs` → `DESIRED 4`.

## 🟡 Y3 — Select Pods that match two conditions at once
Give pods labels `app=shop` + `tier=frontend`, then select only pods matching **both**.

**Verify:** only `p1` matches. Comma = logical AND.

## 🟡 Y4 — Upgrade the image and follow the rollout
Update Deployment `app` to `nginx:1.26`, watch the rollout, then show its history.

**Verify:** rollout completes; history lists ≥2 revisions.

## 🟡 Y5 — One Pod on every node, from a generated manifest
There's no `kubectl create daemonset`. Generate a Deployment YAML and convert it into a working DaemonSet named `ds` (`nginx`).

**Verify:** `DESIRED`/`CURRENT` = number of nodes. A DaemonSet runs one pod **per node** — no `replicas` field.

## 🟡 K1 — Tag several kinds of Pods at once, then annotate the tagged
Setup (`w1e`): `for i in 1 2 3 4 5 6; do k -n w1e run p$i --image=nginx --labels=type=$( [ $i -le 2 ] && echo worker || ([ $i -le 4 ] && echo runner || echo test) ); done`.
Mark every Pod whose `type` is `worker` **or** `runner` with the label `protected=true`, in one command and without naming Pods individually. Then, again without naming Pods, add the annotation `note="do not delete this pod"` to every Pod with `protected=true`.

**Verify:** `k -n w1e get po -l protected=true --no-headers | wc -l` → `4`; `k -n w1e get po -l protected=true -o jsonpath='{.items[*].metadata.annotations.note}'` prints the note four times; `p5`, `p6` are untouched.

## 🟡 K2 — Find a Pod by label and move it to another namespace
Setup: `k create ns w1e-a; k create ns w1e-b; k -n w1e-a run shop-7f3 --image=nginx --labels=system=my-happy-shop; k -n w1e-a run other --image=nginx --labels=system=other`.
The name of the Pod with label `system=my-happy-shop` is unknown to you: find it and move it to namespace `w1e-b` (recreating is fine; keep the labels).

**Verify:** `k -n w1e-b get po --show-labels` shows the Pod with `system=my-happy-shop`; `k -n w1e-a get po` shows only `other`.

## 🟡 K3 — Tidy Pod metadata and show it in a table
Namespace `lb5`. Create Pods `p1`, `p2`, `p3` (`nginx`), all with label `app=v1`. Change `p2` to `app=v2`. With one command, print a table of Pods with a separate column for the value of label `app` (one command, no custom output expression). Add annotations `note=first run` and `owner=ops` to all three. Then remove annotation `note` from `p1` only and label `app` from `p3` only. Show the final annotations of `p1` and the labels of all Pods.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K4 — Place Pods by node property versus by node name
Namespace `pl5`. Mark node `ckad-worker` with `disk=ssd`. Create Pod `ssd-pod` (`nginx`) that the scheduler may place only on a node carrying `disk=ssd`. Create Pod `pinned` (`nginx`) that is assigned directly to `ckad-worker` by node name, bypassing label matching. Show which nodes both Pods landed on. Afterwards remove the label from the node.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K5 — Reserve a node for Pods that opt in
Namespace `tn5`. Make node `ckad-worker` repel new Pods unless they opt in to `tier=frontend` (running Pods stay). Create Pod `tol` (`nginx`) that opts in and runs on `ckad-worker`, and Pod `notol` (`nginx`) that does not opt in. Show where `tol` landed and explain the state of `notol` from the Events (quote the line). At the end, make the node accept ordinary Pods again and show that `notol` got scheduled.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — Choose the workload, then run one agent on every node
**(a)** For each requirement, name the single best workload:
1. A log-collector that must run exactly once on every node.
2. A nightly database backup that runs at 02:00 and exits.
3. A REST API that should run 4 replicas and roll out new versions with zero downtime.
4. A one-time data-migration that must run to completion once.

**(b)** Implement requirement #1 as a workload named `node-agent` (image `busybox`, command `sleep 1d`). Note: `kubectl` has **no** generator for this kind — don't write the manifest from scratch.

**Verify:** pod count equals node count (control-plane is tainted by default, so on kind you'll see one pod per *worker* unless you add a toleration).

## 🔴 R2 — One Service fronting two Deployments
Create Deployments `app-v1` and `app-v2` (each manages only its own Pods) and a Service `shared` that load-balances across the Pods of **both**. Show the Service has endpoints from **both**.

**Verify:** `k get endpointslices -l kubernetes.io/service-name=shared` lists pods from both Deployments. Afterwards explain why re-pointing a Deployment's own selector was not an option.

## 🔴 R3 — Move a whole group of Pods from one stage value to another in one command
Setup (`w1e`): `k -n w1e run a --image=nginx -l stage=test; k -n w1e run b --image=nginx -l stage=test`.
In namespace `w1e`, change every Pod labelled `stage=test` to `stage=qa` in one command, without naming the Pods.

**Verify:** `k -n w1e get pods -l stage=qa --no-headers | wc -l` → `2` (Pods `a` and `b`); `k -n w1e get pods -l stage=test` finds nothing.

## 🔴 R4 — Filter Pods by a missing label and by a list of values
Setup (`w1e`): `k -n w1e run n1 --image=nginx -l tier=web,env=dev; k -n w1e run n2 --image=nginx -l env=qa; k -n w1e run n3 --image=nginx -l env=prod`.
In namespace `w1e`, list (a) Pods that have no `tier` label at all, and (b) Pods whose `env` value is `dev` or `qa`.

**Verify:** (a) returns pods without a `tier` label; (b) returns pods with `env=dev` or `env=qa`.

**🧹 Cleanup:** `k delete ns w1e w1e-a w1e-b --ignore-not-found; rm -f ds.yaml; k delete ns lb5 pl5 tn5 --ignore-not-found`
