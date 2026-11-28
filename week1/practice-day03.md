# Day 3 — Pods II: resources, init containers, QoS

> Theory: [README.md](README.md#day-3--pods-ii-resources-init-containers-qos)

## 🟢 G1 — Add resource requests and limits
Create a pod `sized` (image `nginx`) with CPU request `100m`/limit `250m` and memory request `64Mi`/limit `128Mi`.

**Verify:** `k describe pod sized | grep -A4 Limits` shows the values.

## 🟢 G2 — Requests only
Create Pod `r1` (`nginx`) with requests cpu `100m`, memory `64Mi`.

**Verify:** `k -n w1c get pod r1 -o jsonpath='{.spec.containers[0].resources}'`.

## 🟢 G3 — Guaranteed Pod (requests = limits)
Create Pod `g1` (`nginx`) with requests **and** limits both cpu `200m`, memory `128Mi`.

**Verify:** `k -n w1c get pod g1 -o jsonpath='{.status.qosClass}'; echo` → `Guaranteed`.

## 🟢 G4 — Limits only
Create Pod `l1` (`nginx`) with only limits cpu `250m`, memory `128Mi` (no requests).

**Verify:** `k -n w1c get pod l1 -o jsonpath='{.status.qosClass}'; echo` → **Guaranteed**.

## 🟡 Y1 — One Pod in each QoS class, read back together
Create three pods so you have one **Guaranteed**, one **Burstable**, one **BestEffort**, then print each pod's QoS class in one command.

**Verify:** `qos-g`=Guaranteed, `qos-b`=Burstable, `qos-e`=BestEffort.

## 🟡 Y2 — Content prepared before the main container starts, then served
Create a pod `web-init` with one init container (`busybox`) that writes `Welcome from init` into `/work/index.html` on a shared `emptyDir`, and a main container (`nginx`) that serves that file from `/usr/share/nginx/html`.

**Verify:** `k exec web-init -- cat /usr/share/nginx/html/index.html` → `Welcome from init`.

## 🟡 Y3 — The app starts only after a short wait
Create Pod `gate` where an init container `wait` (`busybox`) sleeps 5s, then the main `app` (`nginx`) starts.

**Verify:** `k -n w1c get pod gate -w` shows `Init:0/1` → `Running`; `k -n w1c logs gate -c wait` → `init`.

## 🟡 Y4 — Two preparation steps run in a fixed order
Create Pod `chain` with init containers `first` then `second` (each `busybox`, echo their name + sleep 2), then main `nginx`. Confirm order.

**Verify:** `k -n w1c logs chain -c first` and `-c second`. Init containers run **sequentially, in order**; each must succeed before the next starts.

## 🟡 Y5 — Find out why a Pod cannot start, then repair it
Create Pod `bad` from `nginx:doesnotexist`, diagnose *why* it won't start, then fix it to `nginx:1.25`.

**Verify:** pod `Running`. **The marks are in the diagnosis** (read Events), not the fix.

## 🟡 K1 — A sized, labelled Pod that runs in its own namespace
In a new namespace `diag`, run Pod `web` (image `nginx:1.27`) so that it carries the labels `app=web` and `tier=frontend`. Its container must be guaranteed `100m` CPU and `64Mi` memory, must never use more than `200m` CPU and `128Mi` memory, and must see an environment variable `APP_MODE` with the value `prod`. Nothing of this may end up in namespace `default`. (6 min)

**Verify:** `k get pod web -n diag --show-labels` shows `app=web,tier=frontend`; `k get pod web -n diag -o jsonpath='{.spec.containers[0].resources}'` shows the requests and limits above; `k exec web -n diag -- printenv APP_MODE` → `prod`; `k get pod web -n default` → NotFound.

---

## 🔴 R1 — Engineer all three QoS classes and prove them
Create three pods so that one lands in each QoS class: `qos-guaranteed`, `qos-burstable`, `qos-besteffort` (all image `nginx`). Then read each pod's QoS class back from the cluster and explain in one line why each landed where it did.

**Verify:** `k -n w1c get pod qos-guaranteed qos-burstable qos-besteffort -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass` prints `Guaranteed`, `Burstable`, `BestEffort` against the matching names.

## 🔴 R2 — A helper that must be up before the app starts and stay up with it
Create Pod `ns` where `feeder` (`busybox`) writes `ok` to a file visible to the main container `app` (`busybox`), which reads it. `feeder` must already be running when `app` starts and must stay up alongside it for the Pod's whole life.

**Verify:** `k -n w1c logs ns -c app` → `ok`. `feeder` is up before `app` starts and is not restarted away or finished while `app` runs.

## 🔴 R3 — A shell next to a running shell-less Pod, without restarting it
Pod `prod` (`nginx`) is running but the image has no shell tools. Without restarting or recreating it, get a `busybox` shell next to it that sees its processes and filesystem.

**Verify:** you get a shell sharing `prod`'s namespaces.

## 🔴 R4 — Rescue a CrashLoopBackOff
Create Pod `loop` from `busybox` with command `sh -c 'exit 1'` (it crash-loops). Read its logs, confirm the failure, then redeploy it so it stays up.

**Verify:** `loop` Running, restarts stop.

**🧹 Cleanup:** `k delete ns w1c; k delete ns diag --ignore-not-found`
