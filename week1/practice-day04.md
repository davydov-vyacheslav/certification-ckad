# Day 4 — Multi-container Pod patterns

> Theory: [README.md](README.md#day-4--multi-container-pod-patterns)

## 🟢 G1 — Classic logging sidecar (shared volume)
Create a pod `logger` with two regular containers sharing an `emptyDir` at `/var/log/app`: container `app` (busybox) appends a timestamped line every 2s to `/var/log/app/app.log`; container `sidecar` (busybox) tails that file to stdout.

**Verify:** `k logs logger -c sidecar -f` streams the timestamped lines.

## 🟢 G2 — Shared emptyDir (writer/reader)
Create Pod `sw` with `writer` (`busybox`, writes `hi` to `/data/msg`, sleeps) and `reader` (`busybox`, sleeps), both mounting one `emptyDir` at `/data`.

**Verify:** `k -n w1d exec sw -c reader -- cat /data/msg` → `hi`.

## 🟢 G3 — Log tailing sidecar
Create Pod `logtail` where `app` (`busybox`) appends timestamps to `/var/log/app.log` and a `sidecar` (`busybox`) tails that file; both share a volume at `/var/log`.

**Verify:** `k -n w1d logs logtail -c sidecar` streams the timestamps the app writes.

## 🟢 G4 — Two-container Pod, basic
Create Pod `duo` with an `nginx` container named `web` and a `busybox` (`sleep 3600`) container named `helper`. Confirm both are Ready.

**Verify:** `READY 2/2`.

## 🟡 Y1 — A log shipper that starts first and stays up with the app
Re-implement the helper from G1 as a **native sidecar** in a pod `logger-native`: the log-shipper runs as an init container with `restartPolicy: Always` (so it starts first and stays up), while the `app` container is a normal container.

**Verify:** `k get pod logger-native` → `Running` with both containers ready; `k logs logger-native -c shipper -f` streams lines.

## 🟡 Y2 — Raw output converted for consumers by a neighbour container
Create Pod `adapter`: `app` (`busybox`) writes raw lines `k=v` to `/shared/raw`; an `adapter` container (`busybox`) reads them and writes an uppercased copy to `/shared/out`. Shared volume at `/shared`.

**Verify:** `k -n w1d exec adapter -c adapter -- cat /shared/out` → `MODE=PROD`.

## 🟡 Y3 — Outbound traffic goes through a neighbour on localhost
Create Pod `amb`: main `app` (`busybox`) curls `localhost:9000`; an `ambassador` (`nginx`) listens on `:9000` and proxies outbound. (For practice, just prove the main can reach the ambassador on localhost.)

**Verify:** containers in one Pod share `localhost`; the `app` reaches the ambassador without a Service.

## 🟡 Y4 — Read one container's logs and run a command in another
Using `duo` from G4: stream **only** the `helper` container's logs, then `exec` a command in **only** the `web` container.

**Verify:** logs/exec target the named container.

## 🟡 Y5 — A RAM-backed scratch space shared by two containers
Create Pod `mem` with two `busybox` containers sharing an `emptyDir` backed by **RAM** (`medium: Memory`) at `/cache`.

**Verify:** `k -n w1d exec mem -c <name> -- df -h /cache` shows a tmpfs mount.

## 🟡 K1 — Fetch images only when needed, and allow a slow shutdown
In namespace `w1d` Deployment `harvester` (2 replicas) runs container `app` (`nginx:1.27`) and container `sidecar` (`nginx:1.27`, `command: ["sleep","1d"]`). Requirements: `app` fetches its image only if the node doesn't already have it; `sidecar` must never fetch an image; on deletion, Pods get up to 60 seconds to shut down gracefully before being killed.

**Verify:** Pods `Running`; deleting a `harvester` Pod's container (or the Pod's node-local restart) does not trigger a new pull of `nginx:1.27` for `app` (no `Pulling` event after the first start); `k -n w1d describe pod` Events show no `Pulling` event for `sidecar` at all, yet it starts from the already cached image; `k -n w1d delete pod <harvester-pod>` on a Pod whose process ignores SIGTERM takes about 60 s before the Pod disappears (the Pod is given up to a minute to finish).

## 🔴 R1 — Adapter pattern (normalize output for an external consumer)
Build a pod `metrics-adapter`: the `app` container (busybox) writes an app-specific status line `STATUS app=ok ts=<epoch>` to `/data/status.raw` every 5s. An `adapter` container (busybox), which sees the same `/data`, reads that file and rewrites it into a Prometheus-style line `app_up 1` in `/data/metrics`, refreshing every 5s. (Conceptually: had this been an **ambassador**, the helper would instead listen on `localhost` and proxy the app's outbound calls.)

**Verify:** `k exec metrics-adapter -c adapter -- cat /data/status.raw` shows the raw app format; `k exec metrics-adapter -c adapter -- cat /data/metrics` shows the normalized `app_up 1`.

## 🔴 R2 — Helper that must not outrun the main container
Create Pod `gated`: main `web` (`nginx`) that must count as Ready only once it really answers HTTP on `/`; a `notifier` sidecar (`busybox`) that writes a file only after sleeping (simulating "wait for main"). Confirm `2/2` Ready.

**Verify:** `k -n w1d get pod gated` → `2/2` once the probe passes.

## 🔴 R3 — Seed, then a long-lived tailer, then the app
Create Pod `full`: `seed` must finish writing `/w/seed` before anything else starts; `tailer` (`busybox`) must start before `app`, stay up for the whole life of the Pod, and keep tailing `/w/app.log`; main `app` (`busybox`) reads the seed then writes to the log. All three see the same `/w`.

**Verify:** `k -n w1d logs full -c app` shows `seeded`; `k -n w1d logs full -c tailer` streams dates.

## 🔴 R4 — Two containers, two volumes
Create Pod `split` where `a` (`busybox`) has its own private scratch directory `/va`, `b` (`busybox`) has its own private scratch directory `/vb`, and both also see one common directory `/shared`. Nothing needs to outlive the Pod. Prove `a` and `b` see `/shared` but not each other's private volume.

**Verify:** `k -n w1d exec split -c b -- cat /shared/a` → `A` (shared works); `/va` does not exist inside `b`.

**🧹 Cleanup:** `k delete ns w1d`
