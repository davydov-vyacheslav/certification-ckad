# Day 2 — Pods I: create, inspect, debug

> Theory: [README.md](README.md#day-2--pods-i-create-inspect-debug)

## 🟢 G1 — Run, inspect, exec
**(a)** Run a pod `box` from `busybox` that stays alive (`sleep 3600`). Show its node and IP, view its full YAML, and exec a command inside it to print its hostname.

**(b)** *(optional; the build lives in [Day 20](../week4/practice-day20.md))* Push a `site:1.0` image you built to the local registry from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md), then run **that** image as a pod named `myimage` instead of a public one — proving your own build actually runs in the cluster.

**Verify (a):** `k get pod box` → `Running`. `k describe pod box` shows the `sleep 3600` args.
**Verify (b):** `curl` returns your own build's HTML, not a stock image's. `k describe pod myimage` shows the image pulled from `localhost:5001`, not Docker Hub.

## 🟢 G2 — Env var on a Pod
Create Pod `e1` (`nginx`) with env `FOO=bar`.

**Verify:** prints `bar`.

## 🟢 G3 — Override the command
Create Pod `c1` (`busybox`) that runs `echo hello; sleep 3600`.

**Verify:** logs show `hello`; pod stays Running.

## 🟢 G4 — Two env vars + a label
Create Pod `e2` (`nginx`), env `A=1` and `B=2`, label `app=demo`.

**Verify:** prints `1 2`; `k -n w1b get pod e2 --show-labels` shows `app=demo`.

## 🟡 Y1 — A container greets from its environment, then idles
Create a pod `greeter` (image `busybox`) that, on start, prints the value of an env var `GREETING` (set to `hello-ckad`) and then sleeps for an hour. Confirm the env var is set inside the container.

**Verify:** `k logs greeter` → `hello-ckad`; `k exec greeter -- printenv GREETING` → `hello-ckad`.

## 🟡 Y2 — Selected config and secret values appear as variables
Given ConfigMap `cm1` (`COLOR=blue`) and Secret `s1` (`pw=hunter2`) in `w1b`, create Pod `mix` (`busybox`, `sleep 3600`) exposing `COLOR` (from cm) and `PW` (from secret) as env.

**Verify:** `k -n w1b exec mix -- sh -c 'echo $COLOR $PW'` → `blue hunter2`.

## 🟡 Y3 — Replace both the entrypoint and the arguments of an image
Create Pod `ca` (`busybox`) where the entrypoint is `sh -c` and the arg is `echo started; sleep 3600`.

**Verify:** `k -n w1b logs ca` → `started`.

## 🟡 Y4 — Every config and secret key becomes a variable
Create Pod `bulk` (`busybox`, `sleep 3600`) that pulls **all** keys from `cm1` and **all** keys from `s1` as env vars.

**Verify:** `k -n w1b exec bulk -- printenv | grep -E 'COLOR|pw'` shows both.

## 🟡 Y5 — Reserve resources and give a port a name
Create Pod `np` (`nginx`) with a container port named `http` (80) and CPU/memory **requests** of 100m / 128Mi.

**Verify:** `k -n w1b get pod np -o jsonpath='{.spec.containers[0].ports[0].name}'` → `http`. Named ports let a Service target `targetPort: http`.

## 🟡 K1 — Pod plus a status one-liner in a file
In namespace `w1b` create Pod `pod1` (image `httpd:2-alpine`, container name `pod1-container`). Write a `kubectl` command that outputs only the Pod's status phase into `~/pod1-status.sh`, then run that script.

**Verify:** `sh ~/pod1-status.sh` prints `Running`; the file contains one `kubectl` command, no output text.

## 🔴 R1 — Diagnose and fix two broken pods
Apply the manifests [assets/day-02/broken-1.yaml](assets/day-02/broken-1.yaml) and [assets/day-02/broken-2.yaml](assets/day-02/broken-2.yaml) (with a mentor, the mentor applies them for you), identify *why* each fails (from the cluster, not by re-reading the YAML), and fix each (recreate the Pod where the API does not allow editing it) so both reach `Running`.

**Verify:** `k get pods` → both `Running`.

## 🔴 R2 — Pod learns its own name and namespace without being told
Create Pod `down` (`busybox`, `sleep 3600`) that knows its own name and namespace through env vars `MY_POD` and `MY_NS`, without hardcoding the values.

**Verify:** `k -n w1b exec down -- sh -c 'echo $MY_POD $MY_NS'` → `down w1b`.

## 🔴 R3 — Pod reads its own labels from a file
Create Pod `dvol` (`busybox`, `sleep 3600`) with label `tier=frontend`, whose own labels are readable inside the container from the file `/etc/pod/labels`, without hardcoding them.

**Verify:** `k -n w1b exec dvol -- cat /etc/pod/labels` shows `tier="frontend"`.

## 🔴 R4 — A fixed name for an IP and a chosen resolver, inside one Pod
Create Pod `dns` (`busybox`, `sleep 3600`) inside which `db.local` resolves to `10.0.0.50` with no DNS server involved, and whose resolver is configured with nameserver `1.1.1.1`.

**Verify:** `k -n w1b exec dns -- cat /etc/hosts | grep db.local` and `... cat /etc/resolv.conf | grep 1.1.1.1`.

**🧹 Cleanup:** `k delete ns w1b; rm -f ~/pod1-status.sh`
