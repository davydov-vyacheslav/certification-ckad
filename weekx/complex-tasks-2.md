# Complex Tasks, Set 2: Fix / Debug / Migrate

18 killer.sh-style tasks, one per topic D2..D19 (Kubernetes 1.37). Every task starts from a **broken or legacy state** that you create with the **Setup** block, then diagnose, repair or evolve. Weights sum to **100**.

## How to run

- Self-time each task (budget is in the table). Timer starts after the Setup block finishes, stops when you believe it is done.
- Docs allowed: **kubernetes.io/docs** and **helm.sh/docs** only. No other tabs, no notes.
- Do the tasks in any order, but one or two per block is realistic: the whole set is ~5.3 h, so split it over several sessions.
- Partial credit: score each task as the fraction of **Verify** lines that pass, times its weight.
- Run the **Verify** block honestly. "It looks fine" does not count.
- Work in the given namespace. Scratch files go to `/tmp/ct2/`.

One-time prep:
```bash
mkdir -p /tmp/ct2
```

## Summary

| # | Topic (day) | Weight | Minutes |
|---|---|:---:|:---:|
| 1 | Pods debug: three broken pods (D2) | 4 | 15 |
| 2 | Start-up order and resource guarantees (D3 + D2) | 4 | 15 |
| 3 | Log shipper that ships nothing (D4 + D3) | 6 | 15 |
| 4 | Labels / selectors / Service endpoints (D5) | 4 | 15 |
| 5 | ConfigMap v1 to v2 migration (D6 + D9) | 4 | 15 |
| 6 | Secrets and ServiceAccount migration (D7 + D6) | 6 | 18 |
| 7 | Pods refused by the namespace policy (D8 + D5) | 6 | 18 |
| 8 | Stuck rollout, rollback, controlled upgrade (D9) | 6 | 18 |
| 9 | Blue-green cutover + broken CronJob (D10) | 8 | 20 |
| 10 | Storage that does not bind or persist (D11) | 6 | 20 |
| 11 | Helm release upgrade + Kustomize overlay (D12) | 6 | 20 |
| 12 | Pods that never become Ready or keep restarting (D13 + D15) | 4 | 15 |
| 13 | Logs, events, debug, API deprecations (D14) | 6 | 18 |
| 14 | Service, DNS, headless, NodePort (D15 + D14) | 6 | 18 |
| 15 | Ingress repair + Gateway API (D16 + D15) | 6 | 20 |
| 16 | NetworkPolicy matrix (D17) (needs the `netpol` cluster) | 6 | 20 |
| 17 | CRD instance + RBAC repair (D18) | 6 | 18 |
| 18 | ResourceQuota, LimitRange, HPA (D19) | 6 | 18 |
| | **Total** | **100** | **~316** |

---

## T1 — Three broken pods *(4%, 15 min)* — D2

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-pods
k -n ct2-pods run p-img --image=nginx:1.99.9
k -n ct2-pods run p-cmd --image=busybox:1.36 --command -- sleeep 3600
cat <<'YAML' | k apply -f -
apiVersion: v1
kind: Pod
metadata: {name: p-cfg, namespace: ct2-pods}
spec:
  containers:
  - name: c
    image: busybox:1.36
    command: ["sh","-c","echo mode=$APP_MODE; sleep 3600"]
    env:
    - name: APP_MODE
      valueFrom:
        configMapKeyRef: {name: app-cfg, key: mode}
YAML
```

In `ct2-pods` three Pods do not run. For each one find out **why** it fails, and write one line per pod `<pod> <reason>` to `/tmp/ct2/t1-reasons.txt` (reason = the status you observe) **before** fixing. Then make all three healthy:
- `p-img` must run nginx `1.27`.
- `p-cmd` must idle for an hour (`sleep 3600`) instead of failing.
- `p-cfg` must see `APP_MODE=debug`; the value must come from ConfigMap `app-cfg`, key `mode`.

Finally all three Pods must be selectable together by `tier=debug`. Pods may be recreated.

**Verify:**
- `k -n ct2-pods get pod p-img p-cmd p-cfg` shows all `Running`, `1/1`.
- `cat /tmp/ct2/t1-reasons.txt` has 3 lines with plausible reasons (image pull error, command not found / start error, config error).
- `k -n ct2-pods exec p-cfg -- printenv APP_MODE` prints `debug`.
- `k -n ct2-pods get pod -l tier=debug --no-headers | wc -l` prints `3`.
- `k -n ct2-pods get pod p-img -o jsonpath='{.spec.containers[0].image}'` prints `nginx:1.27`.

---

## T2 — Start-up order and resource guarantees *(4%, 15 min)* — D3 + D2

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-res
cat <<'YAML' | k apply -f -
apiVersion: v1
kind: Pod
metadata: {name: etl, namespace: ct2-res}
spec:
  initContainers:
  - name: prep
    image: busybox:1.36
    command: ["sh","-c","echo ready > /work/ready; exit 1"]
    volumeMounts: [{name: work, mountPath: /work}]
    resources: {requests: {cpu: 50m, memory: 32Mi}, limits: {cpu: 100m, memory: 64Mi}}
  containers:
  - name: main
    image: busybox:1.36
    command: ["sh","-c","cat /data/ready; sleep 3600"]
    volumeMounts: [{name: work, mountPath: /data}]
    resources: {requests: {cpu: 50m}, limits: {memory: 64Mi}}
  volumes: [{name: work, emptyDir: {}}]
YAML
k -n ct2-res run legacy --image=busybox:1.36 -- sleep 3600
```

Pod `etl` in `ct2-res` never reaches `Running`. Make it run so that container `main` prints `ready` in its logs, and so the scheduler treats it with the highest QoS class: every container, init container included, is sized at exactly cpu `100m` and memory `64Mi`. Then write one line per Pod in the namespace, `<pod> <qosClass>`, to `/tmp/ct2/t2-qos.txt`.

**Verify:**
- `k -n ct2-res get pod etl` is `Running`.
- `k -n ct2-res logs etl -c main` prints `ready`.
- `k -n ct2-res get pod etl -o jsonpath='{.status.qosClass}'` prints `Guaranteed`.
- `cat /tmp/ct2/t2-qos.txt` has `etl Guaranteed` and `legacy BestEffort`.

---

## T3 — Log shipper that ships nothing *(6%, 15 min)* — D4 + D3

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-multi
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: webapp, namespace: ct2-multi}
spec:
  replicas: 2
  selector: {matchLabels: {app: webapp}}
  template:
    metadata: {labels: {app: webapp}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh","-c","while true; do date >> /var/log/app/app.log; sleep 2; done"]
        volumeMounts: [{name: logs, mountPath: /var/log/app}]
      - name: shipper
        image: busybox:1.36
        command: ["sh","-c","tail -F /var/log/app/app.log"]
        volumeMounts: [{name: logs, mountPath: /var/log/shipper}]
      volumes: [{name: logs, emptyDir: {}}]
YAML
```

In Deployment `webapp` (`ct2-multi`) the log shipper never ships anything: its output must show the lines `app` writes. In addition, `shipper` must be a helper that is started before `app`, keeps running next to it for the whole Pod lifetime, and is no longer one of the regular app containers. It must reserve `10m` CPU. Container `app` stays as it is.

**Verify:**
- `k -n ct2-multi rollout status deploy/webapp` succeeds; Pods are `2/2` Ready.
- `k -n ct2-multi describe pod -l app=webapp` shows `shipper` started before `app`, with both running (neither `Completed`) and `app` unchanged.
- `k -n ct2-multi get deploy webapp -o jsonpath='{.spec.template.spec.containers[*].name}'` prints only `app`.
- `shipper` reserves `10m` CPU (`k -n ct2-multi describe pod -l app=webapp`).
- `k -n ct2-multi logs deploy/webapp -c shipper --tail=3` prints date lines.

---

## T4 — Labels, selectors, endpoints *(4%, 15 min)* — D5

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-lbl
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: shop-api, namespace: ct2-lbl}
spec:
  replicas: 3
  selector: {matchLabels: {app: shop, tier: backend}}
  template:
    metadata: {labels: {app: shop, tier: backend}}
    spec:
      containers: [{name: web, image: "nginx:1.27"}]
---
apiVersion: v1
kind: Service
metadata: {name: shop-api, namespace: ct2-lbl}
spec:
  selector: {app: shop, tier: api}
  ports: [{port: 80, targetPort: 80}]
YAML
k -n ct2-lbl run stray --image=nginx:1.27 --labels=app=shop,tier=backend
k -n ct2-lbl run job-a --image=nginx:1.27 --labels=env=prod,tier=batch
k -n ct2-lbl run job-b --image=nginx:1.27 --labels=env=staging,tier=batch
k -n ct2-lbl run job-c --image=nginx:1.27 --labels=env=dev,tier=batch
k -n ct2-lbl run edge --image=nginx:1.27 --labels=env=prod,tier=backend
```

In `ct2-lbl`:
1. Requests through Service `shop-api` must succeed and be served **only** by the 3 Pods of Deployment `shop-api`, never by the bare Pod `stray` (which carries the same `app`/`tier` labels). Do not delete `stray`, do not touch its labels, do not recreate the Deployment.
2. Write the names of the Pods whose `env` is `prod` or `staging` and whose `tier` is not `backend` to `/tmp/ct2/t4-pods.txt` (one per line, `pod/job-a` format is fine), obtained with a single query.
3. Deployment `shop-api` must carry the metadata `owner=team-shop` (not on its Pods).

**Verify:**
- `k -n ct2-lbl get endpointslices -l kubernetes.io/service-name=shop-api -o jsonpath='{.items[*].endpoints[*].addresses[0]}'` lists exactly 3 IPs; none equals the IP of `stray` (`k -n ct2-lbl get pod stray -o wide`).
- `k -n ct2-lbl get deploy shop-api` is `3/3`; `stray` still `Running`.
- `cat /tmp/ct2/t4-pods.txt` is exactly `job-a` and `job-b`.
- `k -n ct2-lbl get deploy shop-api -o jsonpath='{.metadata.annotations.owner}'` prints `team-shop`.

---

## T5 — ConfigMap v1 to v2 migration *(4%, 15 min)* — D6 + D9

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-cfg
cat > /tmp/ct2/site-v1.conf <<'CONF'
server {
  listen 8080;
  location / { return 200 "portal v1\n" }
}
CONF
k -n ct2-cfg create cm portal-cfg --from-literal=LOG_LEVEL=info --from-file=default.conf=/tmp/ct2/site-v1.conf
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: portal, namespace: ct2-cfg}
spec:
  replicas: 2
  selector: {matchLabels: {app: portal}}
  template:
    metadata: {labels: {app: portal}}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        envFrom: [{configMapRef: {name: portal-cfg}}]
        volumeMounts:
        - {name: conf, mountPath: /etc/nginx/conf.d/default.conf, subPath: default.conf}
      volumes: [{name: conf, configMap: {name: portal-cfg}}]
YAML
```

Deployment `portal` in `ct2-cfg` crash-loops. Do **not** edit `portal-cfg`. Instead create a new ConfigMap `portal-cfg-v2` that nobody can modify afterwards, built from a corrected file `/tmp/ct2/site-v2.conf` so that the server answers `portal v2` on port 8080. Switch the Deployment to it:
- The whole `/etc/nginx/conf.d` directory content must come from the ConfigMap (so that later edits of the ConfigMap's files reach the running Pods without a restart).
- `LOG_LEVEL` must be `debug`, coming from `portal-cfg-v2`; only that one variable, not every key of the ConfigMap.

**Verify:**
- `k -n ct2-cfg rollout status deploy/portal` succeeds, 2/2 Ready.
- `k -n ct2-cfg exec deploy/portal -- curl -s localhost:8080` prints `portal v2`.
- `k -n ct2-cfg exec deploy/portal -- printenv LOG_LEVEL` prints `debug`.
- `k -n ct2-cfg patch cm portal-cfg-v2 --type merge -p '{"data":{"x":"y"}}'` is refused (`field is immutable`).
- `k -n ct2-cfg exec deploy/portal -- ls /etc/nginx/conf.d` lists exactly the files held by `portal-cfg-v2` and nothing else.

---

## T6 — Secrets and ServiceAccount migration *(6%, 18 min)* — D7 + D6

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-sec
k -n ct2-sec create cm billing-cfg --from-literal=DB_USER=billing --from-literal=DB_PASSWORD=hunter2 --from-literal=REGION=eu
k -n ct2-sec create secret generic old-api-key --from-literal=key=abc-123-xyz
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: billing, namespace: ct2-sec}
spec:
  replicas: 1
  selector: {matchLabels: {app: billing}}
  template:
    metadata: {labels: {app: billing}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep","3600"]
        envFrom: [{configMapRef: {name: billing-cfg}}]
YAML
```

Deployment `billing` in `ct2-sec` keeps a database password in plain config and uses the namespace's default identity. Harden it:
1. Credentials `username=billing`, `password=S3cr3t-2026` must live in a Secret named `billing-db`.
2. The password must no longer be stored in ConfigMap `billing-cfg` (other keys stay). The container must still see env `DB_PASSWORD` (from `billing-db`), `DB_USER` and `REGION` (from the ConfigMap).
3. The Secret must also be available to the container as files under `/etc/db`, read-only for the container and with owner-only read permission (`0400`).
4. Pods must run under a dedicated ServiceAccount `billing-sa` that gets no API token inside the container, and that can pull images from `registry.example.com` using user `ci`, password `pw`, email `ci@example.com` (store those in a Secret named `regcred`).
5. Write the decoded value of key `key` of Secret `old-api-key` to `/tmp/ct2/t6-key.txt`.

**Verify:**
- `k -n ct2-sec get cm billing-cfg -o jsonpath='{.data}'` has no `DB_PASSWORD`.
- `k -n ct2-sec exec deploy/billing -- printenv DB_PASSWORD DB_USER REGION` prints `S3cr3t-2026`, `billing`, `eu`.
- `k -n ct2-sec exec deploy/billing -- stat -L -c %a /etc/db/password` prints `400`.
- `k -n ct2-sec exec deploy/billing -- ls /var/run/secrets/kubernetes.io` fails (no such directory).
- `k -n ct2-sec describe sa billing-sa` lists `regcred` as the image pull secret; `k -n ct2-sec describe pod -l app=billing` shows the Pod runs as `billing-sa` and has no `kube-api-access` token volume.
- `cat /tmp/ct2/t6-key.txt` is `abc-123-xyz`.

---

## T7 — Pods refused by the namespace policy *(6%, 18 min)* — D8 + D5

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-harden
k label ns ct2-harden pod-security.kubernetes.io/enforce=restricted pod-security.kubernetes.io/enforce-version=latest
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: payments, namespace: ct2-harden}
spec:
  replicas: 2
  selector: {matchLabels: {app: payments}}
  template:
    metadata: {labels: {app: payments}}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh","-c","while true; do date > /tmp/heartbeat; sleep 5; done"]
        securityContext:
          privileged: true
          runAsUser: 0
          capabilities: {add: ["NET_ADMIN"]}
YAML
```

Deployment `payments` in `ct2-harden` has 0 Pods. First find out why and write the cluster's rejection message to `/tmp/ct2/t7-violation.txt`. Then make the Deployment get 2 running Pods **without** weakening the namespace's enforcement. The result must be as locked down as the namespace demands and additionally:
- the process runs as UID `10001`, and files on volumes are group-owned by GID `20000`;
- the container has no capabilities at all and cannot gain privileges;
- the container's root filesystem is not writable, but the app can still write `/tmp/heartbeat`.

**Verify:**
- `k -n ct2-harden get pod -l app=payments` shows 2 Pods `Running`.
- `k -n ct2-harden exec deploy/payments -- id -u` prints `10001`.
- `k -n ct2-harden exec deploy/payments -- grep CapEff /proc/1/status` prints all zeros.
- `k -n ct2-harden exec deploy/payments -- touch /x` fails (read-only filesystem); `... -- cat /tmp/heartbeat` prints a date.
- `k get ns ct2-harden --show-labels` still has `enforce=restricted`.
- `/tmp/ct2/t7-violation.txt` mentions a restricted violation (e.g. `privileged`, `allowPrivilegeEscalation`, `runAsNonRoot`).

---

## T8 — Stuck rollout, rollback, controlled upgrade *(6%, 18 min)* — D9

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-roll
k -n ct2-roll create deployment catalog --image=nginx:1.25 --replicas=3
k -n ct2-roll rollout status deploy/catalog
k -n ct2-roll set image deploy/catalog nginx=nginx:1.26
k -n ct2-roll rollout status deploy/catalog
k -n ct2-roll set image deploy/catalog nginx=nginx:1.26-bogus
```

Deployment `catalog` in `ct2-roll` is not rolling out healthy. Do, in order:
1. Find the cause and write it as one line to `/tmp/ct2/t8-cause.txt`.
2. Restore service to the **last working** version (`nginx:1.26`, not the oldest).
3. Make future updates safe: at most 1 extra Pod during an update, never fewer than the desired replicas available, and only the 5 most recent old ReplicaSets kept.
4. Upgrade to `nginx:1.27` with new requests cpu `50m`, memory `32Mi`, as **one single** rollout (no intermediate rollout in between). The new revision's change-cause must read `upgrade to 1.27`.
5. Save the revision history of the Deployment to `/tmp/ct2/t8-history.txt`.

**Verify:**
- `k -n ct2-roll get deploy catalog` is `3/3`, image `nginx:1.27`, `-o jsonpath='{.spec.paused}'` is empty.
- `k -n ct2-roll describe deploy catalog` shows `RollingUpdateStrategy: 0 max unavailable, 1 max surge`; after the upgrade `k -n ct2-roll get rs` lists at most 6 ReplicaSets (1 current + 5 old), and the stuck `1.26-bogus` ReplicaSet has 0 Pods.
- `k -n ct2-roll rollout history deploy/catalog` last revision has CHANGE-CAUSE `upgrade to 1.27`.
- `/tmp/ct2/t8-history.txt` is non-empty; `/tmp/ct2/t8-cause.txt` mentions the image/tag pull failure.
- The upgrade created **one** new ReplicaSet for 1.27 with the resources set (no intermediate RS with old image + new resources): check `k -n ct2-roll get rs`.

---

## T9 — Blue-green cutover + broken CronJob *(8%, 20 min)* — D10 + D9

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-rel
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: site-blue, namespace: ct2-rel}
spec:
  replicas: 2
  selector: {matchLabels: {app: site, version: blue}}
  template:
    metadata: {labels: {app: site, version: blue}}
    spec:
      containers: [{name: nginx, image: "nginx:1.25"}]
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: site-green, namespace: ct2-rel}
spec:
  replicas: 2
  selector: {matchLabels: {app: site, version: green}}
  template:
    metadata: {labels: {app: site, version: green}}
    spec:
      containers: [{name: nginx, image: "nginx:1.27"}]
---
apiVersion: v1
kind: Service
metadata: {name: site, namespace: ct2-rel}
spec:
  selector: {app: site}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: batch/v1
kind: CronJob
metadata: {name: db-backup, namespace: ct2-rel}
spec:
  schedule: "*/5 * * * *"
  suspend: true
  jobTemplate:
    spec:
      backoffLimit: 6
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: backup
            image: busybox:1.36
            command: ["sh","-c","echo starting; exit 1"]
YAML
```

In `ct2-rel`:
1. Service `site` currently mixes blue (1.25) and green (1.27). Cut over so that every request through `site` is served by green only. Blue must remain defined for a possible rollback but run no Pods (not deleted). Add a ClusterIP Service `site-preview` on port 80 that reaches blue only.
2. CronJob `db-backup` never runs successfully. It must: run every 10 minutes and be active; print `backup ok` and succeed; never run two Jobs at once; keep history of 2 successful and 1 failed Jobs; retry a failed Job at most once; and kill any Job running longer than 60 s.
3. Start one run now as Job `db-backup-manual`, derived from the CronJob's own template, and wait until it completes.

**Verify:**
- `k -n ct2-rel get endpointslices -l kubernetes.io/service-name=site -o jsonpath='{.items[*].endpoints[*].addresses[0]}'` has 2 IPs, all belonging to `site-green` Pods (`k -n ct2-rel get pod -o wide -l version=green`).
- `for i in 1 2 3 4 5 6; do k -n ct2-rel run c$i --rm -i --restart=Never --image=curlimages/curl -- -sI site | grep -i ^server; done` always prints `nginx/1.27.x`.
- `k -n ct2-rel get deploy site-blue` is `0/0`; `site-preview` selector contains `version: blue`.
- `k -n ct2-rel get cronjob db-backup` shows `*/10 * * * *` and `SUSPEND False`; `k -n ct2-rel describe cronjob db-backup` shows `Concurrency Policy: Forbid` and history limits 2 / 1.
- A Job started from it that always fails gets exactly one retry (2 Pods in total) and is stopped after 60 s at the latest (check by temporarily changing the command in a copy, e.g. `k create job t --from=cronjob/db-backup --dry-run=client -o yaml`, and reading its `backoffLimit` / `activeDeadlineSeconds` in the output).
- `k -n ct2-rel get job db-backup-manual` shows `1/1` Complete; `k -n ct2-rel logs job/db-backup-manual` prints `backup ok`; its ownerReference kind is `CronJob`.

---

## T10 — Storage that does not bind or persist *(6%, 20 min)* — D11

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-store
cat <<'YAML' | k apply -f -
apiVersion: v1
kind: PersistentVolume
metadata: {name: pv-legacy}
spec:
  capacity: {storage: 1Gi}
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Delete
  storageClassName: manual
  hostPath: {path: /tmp/ct2-pv}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: data-claim, namespace: ct2-store}
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources: {requests: {storage: 2Gi}}
---
apiVersion: v1
kind: Pod
metadata: {name: writer, namespace: ct2-store}
spec:
  containers:
  - name: w
    image: busybox:1.36
    command: ["sh","-c","date > /data/stamp; sleep 3600"]
    volumeMounts: [{name: d, mountPath: /data}]
  volumes: [{name: d, persistentVolumeClaim: {claimName: data-claim}}]
---
apiVersion: v1
kind: Service
metadata: {name: kv, namespace: ct2-store}
spec:
  selector: {app: kv}
  ports: [{port: 80}]
---
apiVersion: apps/v1
kind: StatefulSet
metadata: {name: kv, namespace: ct2-store}
spec:
  serviceName: kv
  replicas: 2
  selector: {matchLabels: {app: kv}}
  template:
    metadata: {labels: {app: kv}}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        volumeMounts: [{name: data, mountPath: /usr/share/nginx/html}]
  volumeClaimTemplates:
  - metadata: {name: data}
    spec:
      accessModes: [ReadWriteOnce]
      resources: {requests: {storage: 100Mi}}
YAML
```

In `ct2-store`:
1. Pod `writer` is `Pending`. Make it run and write `/data/stamp`, with the data landing on `pv-legacy`. The PV's data must **not** be wiped if its claim is ever deleted (secure that before you touch the claim).
2. StatefulSet `kv` Pods must be individually resolvable by stable DNS names (`kv-0.kv...`). Keep the StatefulSet and its existing PVCs.
3. Prove persistence: write the text `kv0` into `/usr/share/nginx/html/id` in `kv-0`, delete Pod `kv-0`, and confirm the file is still there after it restarts.

**Verify:**
- `k get pv pv-legacy` shows `Bound`, claim `ct2-store/data-claim`, reclaim `Retain`.
- `k -n ct2-store exec writer -- cat /data/stamp` prints a date.
- `k -n ct2-store get svc kv -o jsonpath='{.spec.clusterIP}'` prints `None`.
- `k -n ct2-store run t --rm -i --restart=Never --image=busybox:1.36 -- nslookup kv-0.kv.ct2-store.svc.cluster.local` resolves.
- `k -n ct2-store get pvc` shows `data-kv-0` and `data-kv-1` `Bound`; `k -n ct2-store exec kv-0 -- cat /usr/share/nginx/html/id` prints `kv0` after the restart.

---

## T11 — Helm release upgrade + Kustomize overlay *(6%, 20 min)* — D12

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-pkg
cd /tmp/ct2 && helm create webchart
helm -n ct2-pkg install web ./webchart --set image.tag=1.99.99-nope
mkdir -p /tmp/ct2/kz/base /tmp/ct2/kz/overlays/prod
cat > /tmp/ct2/kz/base/deploy.yaml <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata: {name: api}
spec:
  replicas: 1
  selector: {matchLabels: {app: api}}
  template:
    metadata: {labels: {app: api}}
    spec:
      containers: [{name: api, image: "nginx:1.25"}]
YAML
cat > /tmp/ct2/kz/base/kustomization.yaml <<'YAML'
resources: [deploy.yaml]
YAML
```

1. Helm release `web` (chart `/tmp/ct2/webchart`, namespace `ct2-pkg`) has unhealthy Pods. Write the values the release was installed with to `/tmp/ct2/t11-before.txt`. Then bring the release to a healthy second revision, keeping the same release, driven by a values file `/tmp/ct2/web-values.yaml` that you write (no command-line value overrides): 2 replicas, image tag `1.27`, Service type `ClusterIP`.
2. Without modifying the base, in `/tmp/ct2/kz/overlays/prod` build a `prod` variant of `../../base` and deploy it to namespace `ct2-pkg`: all resource names prefixed `prod-`, all resources labelled `env: prod` (the Deployment must still work and select its Pods), 3 replicas, image `nginx:1.27`, plus a ConfigMap `api-env` containing `MODE=prod`.

**Verify:**
- `helm -n ct2-pkg history web` shows revision 2 `deployed`; `helm -n ct2-pkg get values web` shows `replicaCount: 2`, `tag: "1.27"`.
- `k -n ct2-pkg get deploy web-webchart` is `2/2` with image `nginx:1.27`.
- `cat /tmp/ct2/t11-before.txt` contains `1.99.99-nope`.
- `k -n ct2-pkg get deploy prod-api -o jsonpath='{.spec.replicas} {.spec.template.spec.containers[0].image}'` prints `3 nginx:1.27`; the Deployment is `3/3`.
- `k -n ct2-pkg get deploy,cm -l env=prod` lists `prod-api` and a hashed `prod-api-env-*` ConfigMap.
- `k kustomize /tmp/ct2/kz/overlays/prod` renders without error.

---

## T12 — Pods that never become Ready or keep restarting *(4%, 15 min)* — D13 + D15

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-probe
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: gateway, namespace: ct2-probe}
spec:
  replicas: 3
  selector: {matchLabels: {app: gateway}}
  template:
    metadata: {labels: {app: gateway}}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports: [{containerPort: 80}]
        livenessProbe:
          httpGet: {path: /healthz, port: 80}
          periodSeconds: 5
          failureThreshold: 1
        readinessProbe:
          tcpSocket: {port: 8080}
---
apiVersion: v1
kind: Service
metadata: {name: gateway, namespace: ct2-probe}
spec:
  selector: {app: gateway}
  ports: [{port: 80}]
---
apiVersion: v1
kind: Pod
metadata: {name: worker, namespace: ct2-probe}
spec:
  containers:
  - name: w
    image: busybox:1.36
    command: ["sh","-c","touch /tmp/healthy; sleep 3600"]
    livenessProbe:
      exec: {command: ["cat","/tmp/ready"]}
      periodSeconds: 5
      failureThreshold: 1
YAML
```

In `ct2-probe`:
1. Deployment `gateway`: Pods keep restarting and are never Ready, so Service `gateway` has no endpoints. nginx serves `/` on port 80 and nothing else. Health checking must be correct: liveness must tolerate 3 consecutive failures at a 10 s interval; readiness checks the same endpoint (first check after 2 s); and slow starts must be tolerated by a startup check that only tests that port 80 accepts connections, every 2 s, for up to 60 s.
2. Pod `worker` is killed in a loop although the app is fine (it creates `/tmp/healthy` when up). Make the health check test that file; first check after 5 s, then every 5 s. The Pod must end up recreated and stable.

**Verify:**
- `k -n ct2-probe get pod -l app=gateway` all `1/1 Running`, RESTARTS `0`.
- `k -n ct2-probe get endpointslices -l kubernetes.io/service-name=gateway -o jsonpath='{.items[*].endpoints[*].addresses[0]}'` shows 3 IPs.
- `k -n ct2-probe describe deploy gateway` shows a startup check on TCP port 80 every 2 s tolerating 30 failures, alongside the liveness (10 s, 3 failures) and readiness (delay 2 s) checks.
- `k -n ct2-probe get pod worker` is `Running` with RESTARTS `0` after waiting 60s.

---

## T13 — Logs, events, debug, API deprecations *(6%, 18 min)* — D14

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-obs
mkdir -p /tmp/ct2/legacy
cat > /tmp/ct2/legacy/cronjob.yaml <<'YAML'
apiVersion: batch/v1beta1
kind: CronJob
metadata: {name: cleanup, namespace: ct2-obs}
spec:
  schedule: "0 3 * * *"
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: Never
          containers:
          - {name: c, image: "busybox:1.36", command: ["sh","-c","echo cleanup"]}
YAML
cat > /tmp/ct2/legacy/pdb.yaml <<'YAML'
apiVersion: policy/v1beta1
kind: PodDisruptionBudget
metadata: {name: front-pdb, namespace: ct2-obs}
spec:
  minAvailable: 1
  selector: {matchLabels: {app: front}}
YAML
cat > /tmp/ct2/legacy/ingress.yaml <<'YAML'
apiVersion: networking.k8s.io/v1beta1
kind: Ingress
metadata: {name: front, namespace: ct2-obs}
spec:
  rules:
  - host: front.ct2.local
    http:
      paths:
      - path: /
        backend: {serviceName: front, servicePort: 80}
YAML
cat <<'YAML' | k apply -f -
apiVersion: v1
kind: Pod
metadata: {name: flaky, namespace: ct2-obs}
spec:
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh","-c","for i in 1 2 3; do echo processed job $i; sleep 2; done; echo 'FATAL: db connection refused'; exit 1"]
  - name: idle
    image: busybox:1.36
    command: ["sh","-c","echo idle up; sleep 3600"]
YAML
```

1. The three manifests in `/tmp/ct2/legacy/` are rejected by the current cluster. Fix them **in place** so they are accepted (using the API versions and schemas this cluster serves today, same intended behaviour) and apply all three. Write one line per file `<Kind> <apiVersion>` to `/tmp/ct2/t13-versions.txt`.
2. Pod `flaky` keeps failing. Save the output the `worker` container produced **before its latest restart** to `/tmp/ct2/t13-worker-prev.log`, and the current output of container `idle` to `/tmp/ct2/t13-idle.log`.
3. Save the namespace `ct2-obs` events, oldest first, to `/tmp/ct2/t13-events.txt`.
4. Without restarting or modifying the Pod's existing containers, attach a temporary troubleshooting container named `dbg` (image `busybox:1.36`) that can see the processes of container `idle`, and save the process list it shows to `/tmp/ct2/t13-ps.txt`.

**Verify:**
- `k -n ct2-obs get cronjob cleanup`, `k -n ct2-obs get pdb front-pdb`, `k -n ct2-obs get ingress front` all exist.
- `cat /tmp/ct2/t13-versions.txt` has `CronJob batch/v1`, `PodDisruptionBudget policy/v1`, `Ingress networking.k8s.io/v1`.
- `grep FATAL /tmp/ct2/t13-worker-prev.log` matches; `/tmp/ct2/t13-idle.log` contains `idle up`.
- `/tmp/ct2/t13-events.txt` is non-empty and has `BackOff`.
- `k -n ct2-obs describe pod flaky` lists an ephemeral container `dbg` while `worker` and `idle` were not restarted by it; `/tmp/ct2/t13-ps.txt` lists `sleep 3600`.

---

## T14 — Service, DNS, headless, NodePort *(6%, 18 min)* — D15 + D14

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-net
k create ns ct2-net-client
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: backend, namespace: ct2-net}
spec:
  replicas: 2
  selector: {matchLabels: {app: backend}}
  template:
    metadata: {labels: {app: backend}}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports: [{name: web, containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata: {name: backend, namespace: ct2-net}
spec:
  selector: {app: backend}
  ports: [{port: 8080, targetPort: http}]
YAML
```

In `ct2-net`:
1. Service `backend` (port 8080) must serve both `backend` Pods. Do **not** change the Deployment.
2. A Pod in `ct2-net-client` must reach it via the DNS name `backend.ct2-net.svc.cluster.local:8080`. Prove it with a throwaway Pod there and save the HTTP status code to `/tmp/ct2/t14-code.txt`.
3. Service `backend-hl` (port 80) for the same Pods must make a DNS lookup of `backend-hl.ct2-net.svc.cluster.local` from the client namespace return **both** Pod IPs directly (no virtual IP).
4. Service `backend-np` (port 80) for the same Pods must be reachable from outside the cluster on node port `30080`.
5. Service `ext-api` must make the in-cluster name `ext-api` resolve to the external hostname `api.example.com`.

**Verify:**
- `k -n ct2-net get endpointslices -l kubernetes.io/service-name=backend` has 2 endpoint addresses on port 80.
- `cat /tmp/ct2/t14-code.txt` is `200`.
- `k -n ct2-net-client run d --rm -i --restart=Never --image=busybox:1.36 -- nslookup backend-hl.ct2-net.svc.cluster.local` returns 2 addresses equal to the IPs in `k -n ct2-net get pod -o wide`.
- `k -n ct2-net get svc backend-hl -o jsonpath='{.spec.clusterIP}'` prints `None`.
- `k -n ct2-net get svc backend-np -o jsonpath='{.spec.type} {.spec.ports[0].nodePort}'` prints `NodePort 30080`.
- `k -n ct2-net get svc ext-api -o jsonpath='{.spec.externalName}'` prints `api.example.com`.

---

## T15 — Ingress repair + Gateway API *(6%, 20 min)* — D16 + D15

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-ing
cat <<'YAML' | k apply -f -
apiVersion: apps/v1
kind: Deployment
metadata: {name: web, namespace: ct2-ing}
spec:
  replicas: 1
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
      - {name: e, image: "hashicorp/http-echo:1.0", args: ["-text=web", "-listen=:5678"]}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: api, namespace: ct2-ing}
spec:
  replicas: 1
  selector: {matchLabels: {app: api}}
  template:
    metadata: {labels: {app: api}}
    spec:
      containers:
      - {name: e, image: "hashicorp/http-echo:1.0", args: ["-text=api", "-listen=:5678"]}
---
apiVersion: v1
kind: Service
metadata: {name: web, namespace: ct2-ing}
spec: {selector: {app: web}, ports: [{port: 80, targetPort: 5678}]}
---
apiVersion: v1
kind: Service
metadata: {name: api, namespace: ct2-ing}
spec: {selector: {app: api}, ports: [{port: 80, targetPort: 5678}]}
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: {name: shop, namespace: ct2-ing}
spec:
  rules:
  - host: shop.ct2.local
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend: {service: {name: api-svc, port: {number: 80}}}
      - path: /web
        pathType: Prefix
        backend: {service: {name: web, port: {number: 8080}}}
YAML
```

In `ct2-ing`:
1. Ingress `shop` serves nothing. Make it work end to end: through your ingress controller (reach it the same way as in your earlier practice days), a request with `Host: shop.ct2.local` to `/api` must return `api` and to `/web` must return `web`.
2. Provide the same routing through the Gateway API as well: a Gateway `shop-gw` (using a class that exists in the cluster; plain HTTP on port 80, only for host `shop.ct2.local`) and a route `shop-route` with the same two path rules. Keep the Ingress. *(If the cluster has no Gateway API CRDs or no suitable class, say so, skip part 2 and score only part 1.)*

**Verify:**
- `k -n ct2-ing describe ingress shop` shows backends `api:80` and `web:80` with resolved endpoints, and an ingress class is set.
- `curl -s -H 'Host: shop.ct2.local' http://<controller>/api` prints `api`; `/web` prints `web`.
- `k -n ct2-ing get gateway shop-gw` is `Programmed=True`; `k -n ct2-ing get httproute shop-route -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}'` prints `True`.
- Through the Gateway address both paths return `api` / `web` with the same `Host` header.

---

## T16 — NetworkPolicy matrix *(6%, 20 min)* — D17

> **Prereq:** the `netpol` kind cluster with Calico. Create it with `week4/assets/day-17/setup-netpol.sh create` (it ends with `PASS` when NetworkPolicy is really enforced; a mentor can run it and the check for you) and delete it afterwards with `setup-netpol.sh delete`.

```bash
kubectl config use-context kind-netpol
```

**Setup:**
```bash
k create ns ct2-np
k create ns ct2-np-mon
for p in web api db; do
  k -n ct2-np run $p --image=nginx:1.27 --labels=app=$p --port=80
  k -n ct2-np expose pod $p --port=80
done
k -n ct2-np-mon run prom --image=busybox:1.36 --labels=app=prom -- sleep 3600
cat <<'YAML' | k apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: default-deny, namespace: ct2-np}
spec:
  podSelector: {}
  policyTypes: [Ingress, Egress]
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-web-api, namespace: ct2-np}
spec:
  podSelector: {matchLabels: {app: api}}
  policyTypes: [Ingress]
  ingress:
  - from: [{podSelector: {matchLabels: {app: webb}}}]
YAML
```

Namespace `ct2-np` has a default-deny policy and an existing `allow-web-api` policy that does not do its job. Without deleting `default-deny`, make the traffic below behave as listed (all by **Service name**, so name resolution must work too):

| From | To | Result |
|---|---|---|
| `web` | `api:80` | allowed |
| `web` | `db:80` | **blocked** |
| `api` | `db:80` | allowed |
| `prom` (ns `ct2-np-mon`) | `api:80` | allowed |
| `prom` | `db:80` | **blocked** |
| any Pod in `ct2-np` | cluster DNS | allowed |

Repair `allow-web-api` rather than replacing it, keep everything else denied (no internet egress, no other ingress), and use as few policies as you can. Anything you need to identify a namespace is yours to add.

**Verify:**
- `k -n ct2-np exec web -- curl -s -m 3 -o /dev/null -w '%{http_code}' api` prints `200`; the same to `db` times out (`000`).
- `k -n ct2-np exec api -- curl -s -m 3 -o /dev/null -w '%{http_code}' db` prints `200`.
- `k -n ct2-np-mon exec prom -- wget -qO- -T3 api.ct2-np` returns the nginx page; `... db.ct2-np` fails.
- `k -n ct2-np exec web -- curl -s -m 3 -o /dev/null -w '%{http_code}' https://example.com` fails (egress blocked).
- `k -n ct2-np get netpol` shows `default-deny` still present; `k get ns ct2-np-mon --show-labels` has a label you added.

---

## T17 — CRD instance + RBAC repair *(6%, 18 min)* — D18

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-rbac
cat <<'YAML' | k apply -f -
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: backups.ops.ct2.io}
spec:
  group: ops.ct2.io
  scope: Namespaced
  names: {plural: backups, singular: backup, kind: Backup, shortNames: [bk]}
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required: [target]
            properties:
              target: {type: string}
              retentionDays: {type: integer, minimum: 1}
YAML
sleep 3
cat <<'YAML' | k apply -f -
apiVersion: ops.ct2.io/v1
kind: Backup
metadata: {name: nightly, namespace: ct2-rbac}
spec: {target: "s3://nightly", retentionDays: 7}
---
apiVersion: v1
kind: ServiceAccount
metadata: {name: auditor, namespace: ct2-rbac}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata: {name: backup-reader, namespace: ct2-rbac}
rules:
- apiGroups: [""]
  resources: ["backup"]
  verbs: ["get","list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: auditor-rb, namespace: ct2-rbac}
subjects: [{kind: ServiceAccount, name: auditor-sa, namespace: ct2-rbac}]
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: backup-reader}
YAML
cat > /tmp/ct2/weekly.yaml <<'YAML'
apiVersion: ops.ct2.io/v1beta1
kind: Backup
metadata: {name: weekly, namespace: ct2-rbac}
spec: {target: "s3://weekly", retentionDays: "30"}
YAML
```

1. ServiceAccount `auditor` must be able to read (get, list) `Backup` objects in `ct2-rbac` and nothing else (no writes, no secrets, no other namespace). The existing Role and RoleBinding do not achieve that: repair them, do not create duplicates.
2. `auditor` must also be able to read (get, list) the cluster's CustomResourceDefinitions. Use the names ClusterRole `crd-viewer` and ClusterRoleBinding `auditor-crd`.
3. `/tmp/ct2/weekly.yaml` is rejected by the cluster. Find out why using the cluster's own API documentation, correct the file, and get the object created.
4. Write the data type that the cluster's API documentation gives for the Backup field `retentionDays` to `/tmp/ct2/t17-type.txt`.

**Verify (use `--as=system:serviceaccount:ct2-rbac:auditor`):**
- `k auth can-i list backups.ops.ct2.io -n ct2-rbac --as=...` and `get` are `yes`.
- `k auth can-i delete backups.ops.ct2.io -n ct2-rbac --as=...` and `list secrets -n ct2-rbac` are `no`; `list backups.ops.ct2.io -n default` is `no`.
- `k auth can-i list customresourcedefinitions --as=...` is `yes`.
- `k -n ct2-rbac get bk` lists `nightly` and `weekly`; `k -n ct2-rbac get bk weekly -o jsonpath='{.spec.retentionDays}'` prints `30`.
- `cat /tmp/ct2/t17-type.txt` is `integer`.

---

## T18 — A quota-blocked Deployment that runs and autoscales *(6%, 18 min)* — D19

```bash
kubectl config use-context kind-ckad
```

**Setup:**
```bash
k create ns ct2-quota
cat <<'YAML' | k apply -f -
apiVersion: v1
kind: ResourceQuota
metadata: {name: team-quota, namespace: ct2-quota}
spec:
  hard:
    pods: "3"
    requests.cpu: 500m
    requests.memory: 512Mi
    limits.cpu: "1"
    limits.memory: 1Gi
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: app, namespace: ct2-quota}
spec:
  replicas: 4
  selector: {matchLabels: {app: app}}
  template:
    metadata: {labels: {app: app}}
    spec:
      containers: [{name: nginx, image: "nginx:1.27"}]
YAML
```

Deployment `app` in `ct2-quota` has 0 Pods and cannot reach 4 replicas.
1. Without editing the Deployment's Pod template, make all 4 replicas run. Containers that declare nothing must automatically get requests `cpu: 50m, memory: 64Mi` and limits `cpu: 100m, memory: 128Mi` (object name `defaults`), and no container in the namespace may be allowed more than `cpu: 200m`. The namespace must allow 6 Pods (all other quota values stay).
2. `app` must scale automatically between 2 and 5 replicas, targeting 60% average CPU utilization.
3. Show the limits are enforced: try to create Pod `quota-probe` (nginx:1.27) with cpu request **and** limit both `2`; save the **error message** you get to `/tmp/ct2/t18-denied.txt` (the Pod must not exist).

**Verify:**
- Run the checks below within about 60 s after `app` first shows `4/4` (the ReplicaSet may need a minute to retry). Once the HPA sees idle Pods it scales `app` down towards 2, which is correct: afterwards expect `READY` between 2 and 4 and quota usage of `50m` cpu per running Pod.
- `k -n ct2-quota get deploy app` reaches `4/4` at least once.
- `k -n ct2-quota get limitrange defaults -o yaml` shows the default/defaultRequest/max values above.
- `k -n ct2-quota get quota team-quota -o jsonpath='{.spec.hard.pods}'` prints `6`; `k -n ct2-quota describe quota` shows `requests.cpu` usage equal to 50m times the current number of Pods, out of `500m` (e.g. `200m/500m` with 4 Pods).
- `k -n ct2-quota get hpa app` shows min 2, max 5, target 60%; TARGETS eventually shows a number, not `<unknown>` (needs metrics-server).
- `cat /tmp/ct2/t18-denied.txt` mentions `maximum cpu usage per Container`; `k -n ct2-quota get pod quota-probe` is NotFound.

---

## Cleanup

```bash
k delete ns ct2-pods ct2-res ct2-multi ct2-lbl ct2-cfg ct2-sec ct2-harden ct2-roll ct2-rel ct2-store ct2-pkg ct2-probe ct2-obs ct2-net ct2-net-client ct2-ing ct2-np ct2-np-mon ct2-rbac ct2-quota; k delete pv pv-legacy; k delete crd backups.ops.ct2.io; k delete clusterrole crd-viewer; k delete clusterrolebinding auditor-crd; rm -rf /tmp/ct2
```
