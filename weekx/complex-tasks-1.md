# Complex Tasks — Set 1 (BUILD)

18 multi-step tasks in killer.sh style, one per topic D2..D19. Each combines its topic with 1-2 neighbours. Set 1 flavour: **build from scratch to a spec**.

> **How to run.** Self-time each task (budget in the table). Open **only** [kubernetes.io/docs](https://kubernetes.io/docs/) and [helm.sh/docs](https://helm.sh/docs/). Every task starts with the context switch, so practise the habit. **Partial credit** applies: attempt every step, never leave a YAML un-applied. Weights sum to **100**. Total time is about **5-6 h**: split it over several sessions (3-4 tasks each). Score yourself against each **Verify** block, no hints, no solutions here. Namespaces are prefixed `ct1-`; create them yourself unless the task says otherwise.

| # | Topic (day) | Weight | Minutes |
|---|-------------|:---:|:---:|
| 1 | Pods create/inspect/debug (D2) | 5 | 15 |
| 2 | Resources, init containers, QoS (D3) | 6 | 16 |
| 3 | Multi-container Pods (D4) | 6 | 18 |
| 4 | Workloads + labels/selectors (D5) | 5 | 15 |
| 5 | ConfigMaps (D6) | 5 | 15 |
| 6 | Secrets & ServiceAccounts (D7) | 6 | 16 |
| 7 | Pod hardening and admission policy (D8) | 6 | 18 |
| 8 | Deployment rollouts/rollbacks (D9) | 6 | 16 |
| 9 | Blue-green/canary + Jobs/CronJobs (D10) | 6 | 20 |
| 10 | Persistent storage (D11) | 6 | 20 |
| 11 | Helm & Kustomize (D12) | 6 | 18 |
| 12 | Probes (D13) | 5 | 15 |
| 13 | Logs/events/debug/API deprecations (D14) | 5 | 18 |
| 14 | Services, DNS, headless (D15) | 5 | 16 |
| 15 | Ingress & Gateway API (D16) | 6 | 18 |
| 16 | NetworkPolicies (D17) (needs the `netpol` cluster) | 6 | 18 |
| 17 | CRDs + RBAC (D18) | 5 | 18 |
| 18 | ResourceQuota/LimitRange + HPA (D19) | 5 | 18 |

---

## T1 — Debug-ready Pod with env and labels *(5%, 15 min)* — D2 + D5

```bash
kubectl config use-context kind-ckad
```

Create namespace `ct1-pods`. In it run Pod `reporter` (image `busybox:1.36`), labelled `app=reporter` and `tier=batch`. Its main process must print `<team> <own-ip>` once (team is `platform`; the IP must be the Pod's own IP, supplied by the cluster, not hard-coded) and then stay alive for an hour. Then run a second Pod `broken` (image `busybox:no-such-tag`, stays alive for an hour if it ever starts) in the same namespace and write the exact reason string explaining why its container is waiting to `/tmp/ct1/t1-reason.txt`. Leave `broken` in place.

**Verify:**
- `k -n ct1-pods get pod reporter --show-labels` -> `Running`, labels `app=reporter,tier=batch`.
- `k -n ct1-pods logs reporter` -> `platform <pod-ip>` and the IP equals `k -n ct1-pods get pod reporter -o jsonpath='{.status.podIP}'`.
- `cat /tmp/ct1/t1-reason.txt` -> `ErrImagePull` or `ImagePullBackOff` (matches current state of `broken`).

## T2 — Prepared page with identical guarantee and cap on every container *(6%, 16 min)* — D3 + D6

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-res` create ConfigMap `welcome` with key `page` = `ready`. Run Pod `web` (image `nginx:1.27`) that serves the content of `page` as its index page. Before nginx starts, a separate one-shot step named `prep` (`busybox:1.36`) must read the ConfigMap content from `/cfg` and produce the page file `index.html` in a scratch volume named `work` that nginx serves from `/usr/share/nginx/html`; the scratch data must not outlive the Pod. Every container of the Pod must have the same cpu (`100m`) and memory (`64Mi`) guarantee and cap, so the Pod gets the highest QoS class. Save that QoS class to `/tmp/ct1/t2-qos.txt`.

**Verify:**
- `k -n ct1-res get pod web` -> `Running` (init completed `1/1`).
- `k -n ct1-res exec web -- curl -s localhost` (or `wget -qO- localhost` via a debug pod) -> `ready`.
- `k -n ct1-res get pod web -o jsonpath='{.status.qosClass}'` -> `Guaranteed`; same string in `/tmp/ct1/t2-qos.txt`.
- `k -n ct1-res describe pod web` -> a completed one-shot step named `prep` ran before nginx started (`Terminated`, reason `Completed`).

## T3 — Log shipper that starts first and keeps running *(6%, 18 min)* — D4 + D11

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-side` create Pod `app` whose containers share a scratch volume `logs` mounted at `/var/log/app`:
- `writer` (`busybox:1.36`): `sh -c 'i=0; while true; do echo "line $i" >> /var/log/app/app.log; i=$((i+1)); sleep 2; done'`
- `shipper` (`busybox:1.36`): `tail -F /var/log/app/app.log`. It must be up before `writer` starts, keep running for the whole life of the Pod alongside `writer`, and must not block the Pod from becoming Running.

**Verify:**
- `k -n ct1-side get pod app` -> `Running`, `2/2`.
- `k -n ct1-side describe pod app` -> `shipper` started before `writer`, and both are running (neither `Completed`).
- `k -n ct1-side logs app -c shipper --tail=3` -> lines like `line N`.

## T4 — Keep a Deployment's Pods apart from strays, relabel live Pods *(5%, 15 min)* — D5 + D15

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-lbl` run Deployment `shop` (image `nginx:1.27`, 3 replicas) whose Pods carry labels `app=shop,env=staging` and which manages Pods by `app=shop` only. Then:
1. Create a standalone Pod `orphan` (`nginx:1.27`) with labels `app=shop,env=staging`. Observe that the Deployment does not take it over, work out why, then delete it.
2. Change the `env` label of all existing `shop` Pods to `prod` with a single command, without touching the Deployment and without recreating the Pods.
3. Write the names of Pods matching `env=prod,app=shop`, one per line, sorted, to `/tmp/ct1/t4-pods.txt`.

**Verify:**
- `k -n ct1-lbl get deploy shop` -> `3/3`.
- `k -n ct1-lbl get pods -l app=shop,env=prod --no-headers | wc -l` -> `3`.
- `wc -l < /tmp/ct1/t4-pods.txt` -> `3`; names match `k -n ct1-lbl get pods -l env=prod -o name`.
- `k -n ct1-lbl get pod orphan` -> `NotFound`.

## T5 — ConfigMap from file + literal, env and volume, live update *(5%, 15 min)* — D6 + D3

```bash
kubectl config use-context kind-ckad
```

Create `/tmp/ct1/app.properties` containing `level=info` and `region=eu`. In namespace `ct1-cfg` create ConfigMap `app-conf` holding that file's content under the key `app.properties` plus a key `FEATURE` = `on`. Run Pod `consumer` (`busybox:1.36`, stays alive for an hour) where: the environment variable `FEATURE_FLAG` equals the `FEATURE` value and no other key leaks into the environment; the directory `/etc/app` contains exactly one file, `app.properties`, with the file's content, and nothing else from the ConfigMap. Then change `level` to `debug` in the ConfigMap so that the file inside the already running Pod follows the change without any Pod restart.

**Verify:**
- `k -n ct1-cfg exec consumer -- printenv FEATURE_FLAG` -> `on`.
- `k -n ct1-cfg exec consumer -- ls /etc/app` -> only `app.properties`.
- After the edit (wait up to ~90 s): `k -n ct1-cfg exec consumer -- cat /etc/app/app.properties` -> contains `level=debug`.
- `k -n ct1-cfg get pod consumer -o jsonpath='{.status.containerStatuses[0].restartCount}'` -> `0`.

## T6 — Credentials and registry access for a token-less workload identity *(6%, 16 min)* — D7 + D6

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-sec` create:
- a Secret `db-creds` with `username=app` and `password=S3cr3t!`;
- a registry credential Secret `regcred` (server `registry.example.com`, user `u`, password `p`, email `u@example.com`);
- ServiceAccount `worker`: Pods running as it must automatically use `regcred` for image pulls, and must not get an API token mounted;
- Pod `job-runner` (`busybox:1.36`, stays alive for an hour) running as `worker`. It sees `DB_USER` = the `username` value, and the credentials appear read-only as files `username` and `password` under `/etc/db`.

Write the plain-text password, decoded **from the cluster object** (not typed from memory), to `/tmp/ct1/t6-pass.txt`.

**Verify:**
- `k -n ct1-sec exec job-runner -- printenv DB_USER` -> `app`.
- `k -n ct1-sec exec job-runner -- cat /etc/db/password` -> `S3cr3t!`; `cat /tmp/ct1/t6-pass.txt` -> `S3cr3t!`.
- `k -n ct1-sec get pod job-runner -o jsonpath='{.spec.serviceAccountName}'` -> `worker`; `k -n ct1-sec exec job-runner -- ls /var/run/secrets/kubernetes.io/serviceaccount` -> error (no token mounted).
- `k -n ct1-sec describe sa worker` -> lists `regcred` as the image pull secret; `k -n ct1-sec describe pod job-runner` shows no `kube-api-access` token volume.

## T7 — Locked-down Pod in a namespace that rejects unsafe Pods *(6%, 18 min)* — D8 + D3

```bash
kubectl config use-context kind-ckad
```

Create namespace `ct1-psa` so that the cluster rejects any Pod violating the `restricted` Pod Security Standard (latest version) and also warns about the same violations. In it run Pod `locked` (`busybox:1.36`, stays alive for an hour) that is admitted under that policy and is as locked down as the standard allows: it runs as user and group `10001` and refuses to start as root; no process can gain more privileges than its parent; no Linux capabilities at all; the runtime's default syscall filter is on; the root filesystem cannot be written, yet `/tmp` must stay writable. First try a plain `kubectl run plain --image=busybox:1.36 -n ct1-psa -- sleep 3600` and note it is rejected.

**Verify:**
- `kubectl run plain --image=busybox:1.36 -n ct1-psa -- sleep 3600` -> `forbidden: violates PodSecurity "restricted:latest"`.
- `k get ns ct1-psa --show-labels` -> carries both the enforce and the warn label for `restricted` (the `warn` level is also `restricted`).
- `k -n ct1-psa get pod locked` -> `Running`; `k -n ct1-psa get pod plain` -> `NotFound`.
- `k -n ct1-psa exec locked -- id -u` -> `10001`.
- `k -n ct1-psa exec locked -- touch /x` -> `Read-only file system`; `... touch /tmp/x` -> succeeds.
- `k -n ct1-psa exec locked -- grep CapEff /proc/1/status` -> all zeros.

## T8 — Rollout lifecycle with tuned strategy *(6%, 16 min)* — D9 + D3

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-roll` run Deployment `api` (`nginx:1.26`, 4 replicas, each container asks for `50m` cpu). Its updates must never reduce the number of available Pods below 4 and may create at most 1 extra Pod at a time; a new Pod must stay healthy for 5 seconds before it counts as available; only the 3 most recent old ReplicaSets are kept. Then, leaving a meaningful note in the rollout history for each step:
1. update the image to `nginx:1.27`;
2. update to a non-existent tag `nginx:9.9.9` (the rollout will stall; the service must keep its 4 healthy Pods meanwhile);
3. return to the **previous working** version (`nginx:1.27`) and confirm health.

Write the revision list to `/tmp/ct1/t8-history.txt`.

**Verify:**
- `k -n ct1-roll get deploy api -o jsonpath='{.spec.template.spec.containers[0].image}'` -> `nginx:1.27`.
- `k -n ct1-roll get deploy api` -> `4/4`; `k -n ct1-roll rollout status deploy/api` -> `successfully rolled out`.
- During the stalled step 2, `k -n ct1-roll get deploy api` still shows `4/4` available and at most 5 Pods exist; `k -n ct1-roll describe deploy api` shows the 5-second readiness delay and the 3-ReplicaSet history limit.
- `/tmp/ct1/t8-history.txt` lists several revisions (the rollback creates a new one), each with a meaningful note; `k -n ct1-roll get rs | wc -l` is at most 4 (header + 3 kept).

## T9 — Canary release and a scheduled Job *(6%, 20 min)* — D10 + D15

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-rel`:
1. Run Deployment `site-v1` (`nginx:1.26`, 4 replicas, Pods labelled `app=site,track=stable`) and Deployment `site-v2` (`nginx:1.27`, 1 replica, Pods labelled `app=site,track=canary`). Create an internal Service `site` on port 80 so that both versions serve the same address and roughly 20% of the backends are the new version.
2. Create CronJob `site-ping`: every 5 minutes it runs `busybox:1.36` with `wget -qO- http://site`. A run must never overlap a previous one, a failed attempt must be retried in place rather than by creating a new Pod object, and the history keeps only the last 2 successful and 1 failed Jobs.
3. Trigger one run right now as Job `site-ping-now`, derived from the CronJob, and let it complete.

**Verify:**
- `k -n ct1-rel get endpointslices -l kubernetes.io/service-name=site` -> 5 endpoint addresses in total (`k -n ct1-rel get endpointslices -l kubernetes.io/service-name=site -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | wc -w` -> `5`).
- `k -n ct1-rel describe cronjob site-ping` -> schedule `*/5 * * * *`, `Concurrency Policy: Forbid`, history limits 2 / 1; `k -n ct1-rel get job site-ping-now -o yaml` -> Pod restarts handled inside the same Pod (`restartPolicy: OnFailure`).
- `k -n ct1-rel get job site-ping-now` -> `COMPLETIONS 1/1`; `k -n ct1-rel logs job/site-ping-now` -> nginx welcome HTML.

## T10 — Per-replica storage that survives Pod deletion, plus a pre-provisioned volume *(6%, 20 min)* — D11 + D15

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-data`:
1. Create PV `ct1-pv-static` (1Gi, single-node read-write, backed by the node directory `/tmp/ct1-pv`, storage class name `manual`, its data must be kept when the claim is deleted) and PVC `static-claim` (500Mi, class `manual`) that binds to it.
2. Create a Service `kv` that gives each replica a stable DNS name (no virtual IP, port 80) and a stateful workload `kv` (`nginx:1.27`, 2 replicas, governed by Service `kv`) in which each replica gets its own 100Mi volume (claim name `data`, default StorageClass, single-node read-write) mounted at `/usr/share/nginx/html`.
3. Write the Pod's own hostname into `/usr/share/nginx/html/index.html` in each replica, then delete Pod `kv-0` and confirm the file survives.
4. Create Pod `reader` (`busybox:1.36`, stays alive for an hour) with `static-claim` mounted at `/data`.

**Verify:**
- `k get pv ct1-pv-static` -> `Bound` to `ct1-data/static-claim`.
- `k -n ct1-data get pvc` -> `static-claim`, `data-kv-0`, `data-kv-1` all `Bound`.
- After deleting `kv-0` and its recreation: `k -n ct1-data exec kv-0 -- cat /usr/share/nginx/html/index.html` -> `kv-0`.
- `k -n ct1-data get svc kv -o jsonpath='{.spec.clusterIP}'` -> `None`.
- `k -n ct1-data get pod reader` -> `Running`.

## T11 — Helm release then Kustomize overlay *(6%, 18 min)* — D12 + D9

```bash
kubectl config use-context kind-ckad
```

1. Using Helm, add the `bitnami` repo (`https://charts.bitnami.com/bitnami`; if the repo is unreachable or the image does not pull, use `helm create web` as in the other variant, and adapt replicas and Service type via `--set`) and install release `front` of the `nginx` chart (or `web`) in namespace `ct1-helm` (create it) with 2 replicas and an internal-only Service. Then upgrade to 3 replicas, and return the release to its first state. Write the release listing for that namespace to `/tmp/ct1/t11-helm.txt`.
2. In `/tmp/ct1/kust/` build a base plus overlay without copying or editing the base manifests: `base/` holds Deployment `kweb` (`nginx:1.26`, 1 replica); `overlays/prod/` produces, in namespace `ct1-kust`, Deployment `prod-kweb` (name prefixed `prod-`) with 3 replicas, image `nginx:1.27`, and label `env: prod`. Create the namespace first, then deploy the overlay to the cluster.

**Verify:**
- `helm -n ct1-helm history front` -> 3 revisions, last one `Rollback to 1`; `k -n ct1-helm get deploy` -> 2 replicas (matches revision 1).
- `cat /tmp/ct1/t11-helm.txt` -> contains `front` and `ct1-helm`.
- `k -n ct1-kust get deploy prod-kweb -o jsonpath='{.spec.replicas} {.spec.template.spec.containers[0].image}'` -> `3 nginx:1.27`.
- `k -n ct1-kust get deploy prod-kweb --show-labels` -> contains `env=prod`.

## T12 — Slow starter, gated traffic, self-healing *(5%, 15 min)* — D13 + D15

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-probe` run Deployment `slow` (image `nginx:1.27`, 2 replicas) with this health behaviour:
- A slow starter must be given up to about 60 s (checking `/` on port 80 every 2 s) to come up before any other health check is allowed to act on it.
- Traffic must reach a Pod only once `GET /ready` on port 80 answers 200 (stock nginx answers 404, so Pods start at `0/1`), checked every 3 s.
- A Pod whose port 80 stops accepting connections must be restarted: checked every 10 s, restarted after 3 consecutive failures.

Expose it as Service `slow` (port 80). Then make the Pods Ready **without changing any probe settings**: create the file `/usr/share/nginx/html/ready` in each Pod.

**Verify:**
- Before the fix: `k -n ct1-probe get pods` -> `0/1 Running`, `k -n ct1-probe get endpointslices -l kubernetes.io/service-name=slow` -> no ready addresses.
- After: `k -n ct1-probe get deploy slow` -> `2/2`; `k -n ct1-probe get endpointslices -l kubernetes.io/service-name=slow -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | wc -w` -> `2`.
- Right after creating the Deployment, even a slow-starting Pod is not restarted for about 60 s; once Ready, the Pods stay `1/1` with restart counts all `0`.

## T13 — Triage: events, logs, deprecated API *(5%, 18 min)* — D14 + D2

```bash
kubectl config use-context kind-ckad
```

Create namespace `ct1-triage`. Apply the following manifest. It does not work as written. Fix the live objects so the Pod runs and logs `ok`, and answer the API part.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: checker
  namespace: ct1-triage
spec:
  containers:
  - name: c
    image: busybox:1.36
    command: ["sh","-c","echo $MSG; sleep 3600"]
    env:
    - name: MSG
      valueFrom:
        configMapKeyRef:
          name: msgs
          key: text
```

Tasks:
1. Make `checker` start and print `ok` (the message `ok` is meant to come from a ConfigMap named `msgs`, key `text`).
2. Write the single event `reason` that explained the initial failure to `/tmp/ct1/t13-reason.txt`.
3. Using only what the cluster itself tells you, write to `/tmp/ct1/t13-api.txt` the preferred `apiVersion` for `CronJob` and for `Ingress` in this cluster.
4. Write the 3 most recent events of the namespace in chronological order to `/tmp/ct1/t13-events.txt`.

**Verify:**
- `k -n ct1-triage logs checker` -> `ok`; pod `Running`.
- `cat /tmp/ct1/t13-reason.txt` -> the `reason` that `k -n ct1-triage get events` showed for the first failure.
- `cat /tmp/ct1/t13-api.txt` -> `batch/v1` and `networking.k8s.io/v1`.
- `/tmp/ct1/t13-events.txt` has 3 lines in time order.

## T14 — ClusterIP, NodePort, headless and DNS *(5%, 16 min)* — D15 + D5

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-svc` run Deployment `echo` (`nginx:1.27`, 2 replicas, label `app=echo`). Expose it three ways, all on port 80:
- `echo-cip`: reachable only inside the cluster through one stable virtual IP;
- `echo-np`: also reachable from outside the cluster on every node at port `30080`;
- `echo-hl`: no virtual IP; its DNS name resolves directly to the Pod IPs.

Run Pod `dns-test` (`busybox:1.36`, stays alive for an hour) in a **different** namespace `ct1-svc-client`. From it, reach `echo-cip` using a name that works across namespaces and fetch the page, and write the `nslookup` output for `echo-hl.ct1-svc.svc.cluster.local` (it must list 2 pod IPs) to `/tmp/ct1/t14-dns.txt`.

**Verify:**
- `k -n ct1-svc get svc` -> `echo-cip` ClusterIP, `echo-np` `80:30080/TCP`, `echo-hl` ClusterIP `None`.
- `k -n ct1-svc-client exec dns-test -- wget -qO- echo-cip.ct1-svc.svc.cluster.local` -> nginx HTML.
- `grep -c Address /tmp/ct1/t14-dns.txt` -> at least 3 (server line plus 2 pod addresses).
- `k -n ct1-svc get endpointslices -l kubernetes.io/service-name=echo-np` -> 2 endpoint addresses.

## T15 — Ingress with TLS plus a Gateway API route *(6%, 18 min)* — D16 + D7

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-ing` run Deployments `red` and `blue` (`nginx:1.27`, 1 replica each) that answer `red` / `blue` respectively on `/`, and Services `red`, `blue` (port 80). Then:
1. Create a TLS Secret `shop-tls` from a self-signed certificate for `shop.ct1.local` (generate it with `openssl`).
2. Publish the apps through the installed ingress controller for host `shop.ct1.local` over HTTPS using `shop-tls`: Ingress `shop` sends `/red` (and everything below it) to `red`, and `/blue` (and everything below it) to `blue`.
3. If the Gateway API CRDs are installed (`k get crd gateways.gateway.networking.k8s.io`), also write an `HTTPRoute` `shop-route` to `/tmp/ct1/t15-route.yaml`: it attaches to the existing Gateway `ct1-gw` (assume it exists), serves host `shop.ct1.local` and routes `/red` -> `red`, `/blue` -> `blue`. Validate it against the API server without persisting it if the Gateway doesn't exist. If the CRDs are not installed, skip step 3 and write `no-gateway-api` to `/tmp/ct1/t15-route.yaml`.

**Verify:**
- `k -n ct1-ing get ingress shop -o jsonpath='{.spec.tls[0].secretName}'` -> `shop-tls`.
- `curl -sk --resolve shop.ct1.local:<ingress-port>:127.0.0.1 https://shop.ct1.local:<ingress-port>/red` -> `red`; `/blue` -> `blue`.
- `k -n ct1-ing get ingress shop -o jsonpath='{.spec.rules[0].http.paths[*].path}'` -> `/red /blue`.
- `/tmp/ct1/t15-route.yaml` exists with either a valid HTTPRoute or the marker.

## T16 — Default deny with targeted allow rules *(6%, 18 min)* — D17

> **Prereq:** the `netpol` kind cluster with Calico. Create it with `week4/assets/day-17/setup-netpol.sh create` (it ends with `PASS` when NetworkPolicy is really enforced; a mentor can run it and the check for you) and delete it afterwards with `setup-netpol.sh delete`.

```bash
kubectl config use-context kind-netpol
```

Create namespaces `ct1-net` and `ct1-net-ext` (label `ct1-net-ext` with `team=ext`). In `ct1-net` run Pods `db` (`nginx:1.27`, label `role=db`), `api` (`nginx:1.27`, label `role=api`), `other` (`nginx:1.27`, label `role=other`) and Services `db`, `api` (port 80). Using exactly 5 policies, with these names, make the traffic behave as follows:
1. `default-deny`: by default no Pod in `ct1-net` may send or receive any traffic.
2. `db-from-api`: `db` accepts TCP 80 only from `api` Pods of its own namespace.
3. `api-in`: `api` accepts TCP 80 from any Pod in namespaces labelled `team=ext`.
4. `egress-dns`: every Pod in `ct1-net` may do DNS lookups (port 53, UDP and TCP) to anywhere.
5. `api-to-db`: `api` may reach `db` on TCP 80.

Test clients are throw-away Pods of image `busybox:1.36` (it has `wget`; `nginx:1.27` does not), always started with the label of the role they stand in for, e.g. `k -n ct1-net run t --rm -it --restart=Never --image=busybox:1.36 --labels=role=api -- wget -qO- -T2 db`. Use `role=api`, `role=other` and, in `ct1-net-ext`, `role=x`.

**Verify (use `wget -qO- -T2 <svc>`):**
- client labelled `role=api` -> `db`: succeeds.
- client labelled `role=other` -> `db`: times out.
- client in `ct1-net-ext` -> `api.ct1-net`: succeeds; -> `db.ct1-net`: times out.
- `k -n ct1-net get netpol` -> 5 policies.

## T17 — CRD instance and least-privilege RBAC *(5%, 18 min)* — D18 + D7

```bash
kubectl config use-context kind-ckad
```

1. Teach the cluster a new namespaced resource: group `ct1.example.com`, kind `Backup`, plural `backups`, short name `bk`, version `v1`. A `Backup` must have `spec.target` (text, mandatory) and `spec.keep` (whole number, at least 1); the API server must refuse anything else.
2. In namespace `ct1-rbac` create a `Backup` named `nightly` with `target=db`, `keep=3`. Verify that `keep: 0` is rejected.
3. Create ServiceAccount `backup-op`. Inside `ct1-rbac` only, it may read, list, watch, create and update `backups.ct1.example.com`, and only read and list Pods. It must have no rights anywhere else and no cluster-wide rights.
4. Write the full list of permissions that ServiceAccount has in `ct1-rbac` (as reported by `kubectl auth can-i`) to `/tmp/ct1/t17-can.txt`.

**Verify:**
- `k -n ct1-rbac get bk nightly -o jsonpath='{.spec.keep}'` -> `3`.
- `k -n ct1-rbac apply -f <keep:0 manifest>` -> `Unsupported value`/`should be greater than or equal to 1`.
- `k auth can-i create backups.ct1.example.com --as=system:serviceaccount:ct1-rbac:backup-op -n ct1-rbac` -> `yes`; `... delete backups.ct1.example.com ...` -> `no`; `... get pods -n default` -> `no`.
- `grep -c backups /tmp/ct1/t17-can.txt` -> at least 1.

## T18 — A capped namespace that fills in defaults and autoscales *(5%, 18 min)* — D19 + D3

```bash
kubectl config use-context kind-ckad
```

In namespace `ct1-cap` set up:
1. Per-container sizing: a container that declares nothing gets `50m` cpu / `32Mi` memory as its request and `200m` cpu / `128Mi` memory as its limit; no single container may ask for more than `500m` cpu. Name the object `defaults`.
2. A namespace-wide cap named `cap`: at most 6 Pods, `500m` total cpu requests, `1` total cpu limit, `512Mi` total memory requests.
3. Deployment `load` (`registry.k8s.io/hpa-example`, 1 replica, **no** resources written in the manifest) with Service `load` (port 80), and automatic scaling `load` that keeps average CPU at 50% with between 1 and 4 replicas. (If `metrics-server` is not present, create it anyway; note `<unknown>` targets.)
4. Try to create Pod `huge` (`nginx:1.27`) with cpu request **and** limit both `800m`; it must be rejected. Write the exact rejection line to `/tmp/ct1/t18-reject.txt`.

**Verify:**
- `k -n ct1-cap get pod -l app=load -o jsonpath='{.items[0].spec.containers[0].resources}'` -> shows defaults from the LimitRange.
- `k -n ct1-cap describe quota cap` -> shows used vs hard values.
- `k -n ct1-cap get hpa load -o jsonpath='{.spec.minReplicas} {.spec.maxReplicas} {.spec.metrics[0].resource.target.averageUtilization}'` -> `1 4 50`.
- `cat /tmp/ct1/t18-reject.txt` -> contains `maximum cpu usage per Container`.

---

**Cleanup:** `for n in $(kubectl get ns -o name | grep 'ct1-'); do kubectl delete $n --wait=false; done; kubectl delete pv ct1-pv-static; kubectl delete crd backups.ct1.example.com; helm -n ct1-helm uninstall front; rm -rf /tmp/ct1 /tmp/ct1-pv`
