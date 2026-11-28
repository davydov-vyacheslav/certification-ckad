# Day 11 — Volumes & persistence (PV/PVC)

> Theory: [README.md](README.md#day-11--volumes--persistence-pvpvc)

> Namespace `w3a` for the extra tasks below. A **PVC** is a request; a **PV** is the actual storage; a **StorageClass** provisions PVs dynamically. On kind, the default StorageClass is `standard` (local-path, `WaitForFirstConsumer`).

---

## 🟢 G1 — Claim some storage (dynamic provisioning)
Create a PVC `data-pvc` requesting `1Gi`, access mode `ReadWriteOnce`, using the default StorageClass. Check its status.

**Verify:** `STATUS` is `Pending` (kind's default class waits for the first consumer, so this is expected); it becomes `Bound` only after a Pod uses it (see G3).

## 🟢 G2 — A dynamic PVC (WaitForFirstConsumer)
Create PVC `data` (1Gi, `ReadWriteOnce`, default StorageClass).

**Verify:** status is `Pending` until a pod uses it (kind's `standard` is `WaitForFirstConsumer`) — that's **correct**, not broken.

## 🟢 G3 — Mount the PVC
Create Pod `app` (`nginx`) mounting `data` at `/usr/share/nginx/html`.

**Verify:** `k -n w3a get pvc data` flips to `Bound` once the pod schedules; pod is `Running`.

## 🟢 G4 — hostPath volume
Create Pod `hp` (`busybox`, `sleep 3600`) mounting a **hostPath** `/tmp/hpdemo` at `/data`.

**Verify:** `k -n w3a exec hp -- sh -c 'echo x > /data/f'` writes to the node's `/tmp/hpdemo`.

---

## 🟡 Y1 — Data written by one Pod is read by another
Create a pod `writer` (busybox) that mounts `data-pvc` at `/data` and writes `persisted!` to `/data/marker`. Delete the pod, create a new pod `reader` mounting the same PVC, and show the file is still there.

**Verify:** `reader` prints `persisted!` even though it's a brand-new pod.

## 🟡 Y2 — Pre-provisioned storage gets claimed and bound
Create a static `hostPath` PV `pv-manual` (1Gi, `storageClassName: manual`) and a PVC `claim-manual` that binds to it.

**Verify:** `k -n w3a get pvc claim-manual` → `Bound` to `pv-manual`.

## 🟡 Y3 — A file outlives the Pod that created it
Write a file via a pod using `data`, delete the pod, then a **new** pod sees the file.

**Verify:** the new pod prints `persisted`.

## 🟡 Y4 — Storage requested from an explicitly chosen class
Create PVC `fast` requesting `storageClassName: standard` explicitly (1Gi, RWO).

**Verify:** `k get storageclass` shows `standard`; the PVC uses it.

## 🟡 Y5 — Find why a storage request never completes
PVC `broken` requests `storageClassName: gold` (which doesn't exist) and stays Pending. Diagnose and fix it to use `standard`.

**Verify:** the recreated PVC binds (or Pending-by-design if WaitForFirstConsumer). **Always read the PVC Events first** — Pending can mean "no matching PV", "bad class", or "waiting for consumer" (the last is normal).

---

## 🟡 K1 — An unservable storage request and its recorded reason
Create a storage class `moon-retain` served by a provisioner named `moon-retainer` (no such provisioner runs in the cluster); volumes it creates must be kept, not deleted, when their claim goes away. In namespace `w3a` request 3Gi of it as claim `moon-pvc-126`, writable from a single node. The claim cannot be satisfied. Write the **event message** that explains why into `~/pvc-126-reason`.

**Verify:** `k -n w3a get pvc moon-pvc-126` → `Pending`; `cat ~/pvc-126-reason` is the event text (waiting for a volume to be created by the external provisioner `moon-retainer`).

## 🟡 K2 — Files move between your machine and a container
Namespace `cp11`. Pod `src` (`busybox`, `sleep 3600`). Get `/etc/passwd` out of the Pod into a local file `./passwd-copy`. Create a local file `local.txt` containing `from-host` and get it into the Pod at `/tmp/local.txt`. Prove both directions.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K3 — A storage request that never finds its volume
Setup:
```bash
k create ns pv11
k apply -f - <<'EOT'
apiVersion: v1
kind: PersistentVolume
metadata: {name: small-pv}
spec:
  capacity: {storage: 1Gi}
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  hostPath: {path: /mnt/small}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: big-pvc, namespace: pv11}
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources: {requests: {storage: 5Gi}}
EOT
```
Namespace `pv11`. PV `small-pv` and PVC `big-pvc` exist; the PVC is `Pending`. Find the cause in the Events (quote the line). Fix it so the claim ends up bound to `small-pv`; the PV must not be deleted or resized. Then create Pod `app` (`busybox`, `sleep 3600`) that mounts the PVC at `/data`, write `ok` to `/data/f`, and show that the file lives on the PV.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — Static PV/PVC binding + diagnose a stuck claim
**(a)** Make a node-local `2Gi` volume `pv-manual` backed by `/tmp/pv` (admin-created, one node read-write, not tied to any provisioner) and a claim `pvc-manual` that ends up bound to exactly that volume. **(b)** Create a claim `pvc-bad` that asks for a storage class named `nonexistent` and explain why it stays `Pending`.

**Verify:** `pvc-manual` is `Bound`; `pvc-bad` is `Pending` with an event explaining the missing class.

## 🔴 R2 — Shared-write storage that never provisions
Request storage that many nodes can write at the same time from the default storage class, and explain what happens.

**Verify:** it stays Pending — local/hostPath provisioners only support `ReadWriteOnce`.

## 🔴 R3 — Grow a claim that is too small
Setup:
```bash
k -n w3a apply -f - <<'EOT'
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: grow}
spec:
  accessModes: [ReadWriteOnce]
  resources: {requests: {storage: 1Gi}}
---
apiVersion: v1
kind: Pod
metadata: {name: grow-user}
spec:
  containers:
  - {name: c, image: busybox:1.36, command: [sleep, "3600"], volumeMounts: [{name: v, mountPath: /data}]}
  volumes: [{name: v, persistentVolumeClaim: {claimName: grow}}]
EOT
```
Namespace `w3a`. Claim `grow` is bound and holds 1Gi; it must be 2Gi without recreating it or losing data. Try to request 2Gi, find out why the cluster refuses, and change the cluster so the larger request is accepted. Say honestly what the storage backend does with the request afterwards.

**Verify:** the first attempt is rejected with a message you can quote; afterwards `k -n w3a get pvc grow -o jsonpath='{.spec.resources.requests.storage}'` prints `2Gi` and the claim object is the same one (same `uid`). On kind the backend cannot resize local-path volumes, so `status.capacity` may stay `1Gi`; the task checks that the request is accepted.

## 🔴 R4 — A volume that survives its claim
Create a volume `pv-retain` that must keep its data and object after its claim is deleted. Bind it to a claim, delete the claim, and show the volume isn't removed.

**Verify:** PV shows `Released`.

**🧹 Cleanup:** `k delete ns w3a; k delete pv pv-manual pv-retain small-pv --ignore-not-found; k delete ns cp11 pv11 --ignore-not-found`
