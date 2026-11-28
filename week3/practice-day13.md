# Day 13 — Probes: liveness, readiness, startup

> Theory: [README.md](README.md#day-13--probes-liveness-readiness-startup)

> Namespace `w3c` for the extra reps below. **Liveness** restarts a stuck container; **readiness** gates traffic; **startup** protects slow boots.

---

## 🟢 G1 — A liveness exec probe
Create a pod `live` (busybox) that creates `/tmp/healthy`, then deletes it after 30s. Add a **liveness** exec probe `cat /tmp/healthy` (initial delay 5s, period 5s) so the container restarts once the file disappears.

**Verify:** `k get pod live` shows `RESTARTS` climbing once the file is removed; `k describe pod live` logs `Liveness probe failed`.

## 🟢 G2 — HTTP liveness
Create Pod `live` (`nginx`) with a liveness httpGet on `/` :80.

**Verify:** `k -n w3c describe pod live` shows the liveness probe; pod stays healthy.

## 🟢 G3 — HTTP readiness
Create Pod `ready` (`nginx`) with a readiness httpGet on `/` :80.

**Verify:** pod becomes `Ready 1/1`. A not-ready pod is removed from Service endpoints (see R1(b)).

## 🟢 G4 — Exec liveness
Create Pod `exec` (`busybox`, creates `/tmp/ok` then sleeps) with an **exec** liveness probe checking that file exists.

**Verify:** pod stays Running (the file exists, probe passes).

---

## 🟡 Y1 — Web pod with boot grace, traffic gate and self-healing
Create a pod `web-ready` (image `nginx`) with: a **startup** httpGet probe on `/` port 80 (`failureThreshold: 30`, `periodSeconds: 2` → up to 60s to boot); a **readiness** httpGet on `/` port 80 (period 5s); and a **liveness** httpGet on `/` port 80.

**Verify:** `k describe pod web-ready` lists all three probes; the pod reports `READY 1/1`.

## 🟡 Y2 — Slow boot gets time before health checks begin
Create Pod `slowboot` (`nginx`) with a **startup** probe (allow up to ~30s to boot) plus a liveness probe; liveness only kicks in after startup succeeds.

**Verify:** `describe` shows both; while the startup probe runs, the liveness probe is suppressed.

## 🟡 Y3 — Pod takes traffic once its port accepts connections
Create Pod `tcp` (`nginx`) with a readiness probe using **tcpSocket** on port 80.

**Verify:** pod becomes Ready once the port accepts connections.

## 🟡 Y4 — Health check with set timing and failure tolerance
Create Pod `tuned` (`nginx`) with a liveness probe: `periodSeconds 5`, `timeoutSeconds 2`, `failureThreshold 3`, `successThreshold 1`.

**Verify:** `describe` reflects the values.

## 🟡 Y5 — Unhealthy pods receive no Service traffic
Create Deployment `gated` (`nginx`) with a readiness probe pointing at a **wrong** path `/healthz` (404). Show its pods are **not** in the Service's endpoints.

**Verify:** pods are `0/1`, endpoints empty.

---

## 🟡 K1 — A web Pod that is only trusted once it answers
Setup: `k create ns diag`.
Namespace `diag`. Pod `probe-app` (`nginx:1.27`). It must receive traffic only after `/` on port 80 answers over HTTP, checked 5 seconds after start and then every 10 seconds. It must be restarted when port 80 stops accepting TCP connections, checked 10 seconds after start and then every 5 seconds, tolerating 3 failed checks in a row. Then write the QoS class of this Pod into `qos.txt` in the current directory; take the value from the cluster with a kubectl command, not by hand.

**Verify:** `k -n diag get pod probe-app` → `1/1 Running`; `k -n diag get pod probe-app -o yaml` shows both checks with the stated type, path/port and timings; `cat qos.txt` matches `k -n diag get pod probe-app -o jsonpath='{.status.qosClass}'`.

## 🔴 R1 — Rescue a restart-looping pod + show a Running pod gets no traffic
**(a)** Apply [assets/day-13/flap.yaml](assets/day-13/flap.yaml) in `w3c`; the Pod restart-loops although the app inside is healthy. Diagnose *why* and fix it so it runs stably while the app is still health-checked. **(b)** Create Deployment `gated` (`nginx`) whose pod stays `Running` but is reported not ready, put a Service `gated` in front of it, and show the pod receives no traffic (is absent from the Service endpoints).

**Verify:** `k get pod flap` shows `RESTARTS` not growing for 1 minute while the app itself still answers; the `gated` pod is `Running` with `READY 0/1`, and `k get endpointslices -l kubernetes.io/service-name=gated` lists no ready addresses.

## 🔴 R2 — A healthy-looking container that keeps restarting
Create Pod `flap2` (`busybox`) that creates `/tmp/ok`, removes it after 20s, and is health-checked by running a command that needs that file. Observe what happens to the container and explain.

**Verify:** after ~20s the probe fails and the container **restarts** (RESTARTS climbs); `describe` shows `Liveness probe failed`.

## 🔴 R3 — Slow boot without kills, fast crash detection
A slow-booting app (~60 s) must not be killed while it boots, yet a crash after boot must be detected within seconds. Explain (and demonstrate) why a big initial delay on the liveness check is a worse answer than the proper mechanism.

**Verify:** a demo Pod (`busybox`, serves nothing for the first 60 s, then keeps running) shows `RESTARTS 0` and becomes `Ready` after the boot; after you kill its main process, the restart happens within ~10 s; and you can state in one sentence why a fixed 60 s delay fails both cases.

## 🔴 R4 — Health-check a gRPC server without wrappers
Create Pod `grpcp` whose container serves gRPC on port 50051 and is health-checked natively over gRPC (no exec or HTTP wrappers).

**Verify:** `k -n w3c describe pod grpcp` shows a liveness check against port 50051 over gRPC.

**🧹 Cleanup:** `k delete ns w3c; k delete ns diag --ignore-not-found`
