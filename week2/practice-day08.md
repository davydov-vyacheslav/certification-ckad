# Day 8 — SecurityContext & capabilities

> Theory: [README.md](README.md#day-8--securitycontext--capabilities)

## 🟢 G1 — Run as a specific non-root user
Create a pod `ctx-user` (busybox, `sleep 3600`) that runs as UID `1000` and GID `3000`. Confirm with `id`.

**Verify:** `id` shows `uid=1000 gid=3000`.

## 🟢 G2 — Run as a specific user
Create Pod `u1` (`busybox`, `sleep 3600`) running as UID 1000 (pod-level).

**Verify:** `k -n w2c exec u1 -- id -u` → `1000`.

## 🟢 G3 — Enforce non-root
Create Pod `nr` (`busybox`, `sleep 3600`) that **must not** run as root, with UID 1000. Then show that flipping it to UID 0 is rejected.

**Verify:** `k -n w2c get pod nr` → `Running`; `k -n w2c exec nr -- id -u` → `1000`. Now set `runAsUser: 0` and re-apply: the pod is **blocked** with `container has runAsNonRoot and image will run as root`.

## 🟢 G4 — fsGroup for volume ownership
Create Pod `fsg` (`busybox`, `sleep 3600`) with `fsGroup: 2000` and an `emptyDir` at `/data`; show the mount is group-owned by 2000.

**Verify:** `k -n w2c exec fsg -- ls -ld /data` shows group `2000`.

## 🟡 Y1 — Immutable container that can still write scratch data
Create a pod `ctx-hard` (image `nginx`) with `readOnlyRootFilesystem: true` and `allowPrivilegeEscalation: false`, an `emptyDir` mounted at `/tmp` so processes can still write scratch data, and pod-level `fsGroup: 2000` so a mounted volume is group-owned by 2000.

**Verify:** writing to `/root` fails, writing to `/tmp` succeeds, `/tmp` group is `2000`.

## 🟡 Y2 — Container runs as a different user than its Pod
Create Pod `ovr` where pod-level `runAsUser: 1000` but the **container** runs as 2000.

**Verify:** `k -n w2c exec ovr -- id -u` → `2000`.

## 🟡 Y3 — Container keeps only the one privilege it needs
Create Pod `caps` (`nginx`) that drops **all** capabilities and adds back **NET_BIND_SERVICE**.

**Verify:** `k -n w2c get pod caps -o jsonpath='{.spec.containers[0].securityContext.capabilities}'` shows the drop/add.

## 🟡 Y4 — Container cannot modify its own filesystem
Create Pod `ro` (`busybox`, `sleep 3600`) with a **read-only root FS**, plus a writable `emptyDir` at `/tmp`.

**Verify:** `k -n w2c exec ro -- sh -c 'touch /tmp/ok && touch /root/bad'` → `/tmp/ok` succeeds, `/root/bad` fails (read-only).

## 🟡 Y5 — Process cannot gain extra privileges
Create Pod `noesc` (`busybox`, `sleep 3600`) with `allowPrivilegeEscalation: false`.

**Verify:** `k -n w2c get pod noesc -o jsonpath='{.spec.containers[0].securityContext.allowPrivilegeEscalation}'` → `false`.

## 🟡 K1 — Bare Pod becomes a replicated, unprivileged app
Setup: `k create ns w2c-k; k -n w2c-k run holy-api --image=nginx:1.27 --dry-run=client -o yaml > ~/holy-api-pod.yaml; k apply -f ~/holy-api-pod.yaml`.
Convert the Pod into Deployment `holy-api` with 3 replicas whose container cannot gain more privileges than its parent process and is not privileged. Save the manifest as `~/holy-api-deployment.yaml`, apply it and delete the original Pod once the Deployment's Pods run.

**Verify:** `k -n w2c-k get deploy holy-api` → `3/3`; `k -n w2c-k get po` shows only Deployment Pods; the container cannot escalate privileges and is not privileged.

## 🔴 R1 — Minimal privileges, then fix a broken Pod
**(a)** Create a pod `caps` (busybox, `sleep 3600`) whose container has no Linux capabilities except the one that allows binding to ports below 1024. Verify the effective capabilities.
**(b)** You're given the manifest [assets/day-08/enforce.yaml](assets/day-08/enforce.yaml) which **fails to start**. Diagnose and fix it so it runs as UID 1000 without weakening its rule that the container must not run as root.


**Verify:** (`k -n w2c ...`) `caps` shows the dropped/added capabilities; `enforce` reaches `Running` as UID 1000.

## 🔴 R2 — Syscalls filtered by the runtime's standard profile
Create Pod `sec` (`nginx`) whose syscalls are filtered by the container runtime's default profile.

**Verify:** the Pod is Running, and a syscall the standard profile blocks fails inside it, e.g. `k exec sec -- unshare -U true` reports `Operation not permitted` (compare with a plain nginx Pod, where `grep Seccomp: /proc/1/status` shows `0`, versus `2` in `sec`).

## 🔴 R3 — Container with unrestricted access to the node
Create Pod `priv` (`busybox`, `sleep 3600`) whose container has full access to the node's devices and capabilities, and note why this is dangerous.

**Verify:** the container sees the node's devices (e.g. `ls /dev` is much longer than in a normal Pod) and `grep CapEff /proc/1/status` shows the full capability mask. **⚠️ Risk:** such a container is effectively root on the node. Avoid unless you genuinely need host-level access (rare for app workloads).

## 🔴 R4 — Fully hardened Pod
Create Pod `hard` (`busybox`, `sleep 3600`) locked down as far as possible: it runs as UID 1000 and is refused root, has no Linux capabilities, cannot gain privileges, and its filesystem is immutable except for `/tmp`.

**Verify:** pod Running; `id -u` → 1000; writes succeed only under `/tmp`. **This is the "restricted" Pod Security Standard shape** — memorize it.

**🧹 Cleanup:** `k delete ns w2c; k delete ns w2c-k --ignore-not-found; rm -f ~/holy-api-pod.yaml ~/holy-api-deployment.yaml`
