# Day 14 — Logs, events, debugging & API deprecations

> Theory: [README.md](README.md#day-14--logs-events-debugging--api-deprecations)

> Namespace `w3d` for the extra reps below. Diagnosis speed wins exam marks: logs, events, ephemeral debug, port-forward, and recognizing dead API versions.

---

## 🟢 G1 — Logs and events
Create a deployment `noisy` (busybox) whose container prints a line every 2s. Follow its logs, then list cluster events sorted by time.

**Verify:** log lines stream; events show the deployment/replicaset/pod creation.

## 🟢 G2 — Read & follow logs
Create Deployment `noisy` (`busybox`, loops printing the date) and follow its logs.

**Verify:** timestamps stream live.

## 🟢 G3 — Logs from a crashed instance
A Pod crash-looped. Retrieve logs from its **previous** (terminated) container.

**Verify:** prints `dying` from the last failed run.

## 🟢 G4 — Events via describe
Create a Pod with a bad image and read **why** from its events.

**Verify:** Events show `Failed to pull image`. `describe` is your first move on any "why won't this start?" task.

---

## 🟢 K1 — Resource usage per container, sorted
Show CPU/memory usage per container (not per Pod) in all namespaces, with the biggest memory consumer first, and write the result to `top.txt`. In the answer, name the container with the highest memory usage. Requires metrics-server.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 Y1 — Inspect a pod's load and internals, reach it locally
With metrics-server installed ([week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md)): show resource usage of pods; describe the `noisy` deployment's pod; exec a shell into it; and port-forward an nginx pod's port 80 to localhost:8080.

**Verify:** `k top pod` prints metrics (if it errors with "Metrics API not available", the metrics-server isn't ready/patched); `curl localhost:8080` returns nginx HTML.

## 🟡 Y2 — Recent log lines from one container only
For a multi-container pod, get the **last 20 lines** from a specific container over the **last 1 minute**.

**Verify:** output is limited to that container, last 20 lines, last minute.

## 🟡 Y3 — Spot the latest problem in a namespace's timeline
List recent events in `w3d` sorted by time to spot the latest problem.

**Verify:** events appear oldest→newest; the `events --for` form scopes to one object.

## 🟡 Y4 — Inspect a shell-less pod from beside it
Pod `mini` runs a minimal image with no shell. Attach an ephemeral `busybox` to inspect it.

**Verify:** you get a shell sharing `mini`'s namespaces.

## 🟡 Y5 — Reach a Pod from your machine without a Service
Expose Pod `mini` on localhost:8080 and curl it without a Service.

**Verify:** the nginx welcome line returns.

---

## 🟡 K2 — Crash evidence saved, debug tool added in place
Setup: `k create ns w3d-k; k -n w3d-k run mystery-pod --image=busybox:1.36 -- sh -c 'echo "ERROR: db unreachable" >&2; sleep 2; exit 1'`.
Pod `mystery-pod` keeps crashing. Write the error output of its crashed run into `~/error.log`. Then attach to the same running Pod, without recreating it, a debugging container named `debugger` (image `bash:5`, command `sleep 30d`).

**Verify:** `cat ~/error.log` contains `ERROR: db unreachable`; `mystery-pod` was not recreated (same `uid`, no new Pod) and now shows an extra container entry named `debugger` running `sleep 30d`.

## 🟡 K3 — Which pods fail health checks across namespaces
Setup (run it, then forget how it works):
```bash
for ns in ev-a ev-b ev-c; do k create ns $ns; done
mk() { cat <<EOT | k -n $1 apply -f -
apiVersion: v1
kind: Pod
metadata: {name: $2}
spec:
  containers:
  - name: c
    image: busybox:1.36
    command: [sh, -c, "touch /tmp/ok; sleep 3600"]
    livenessProbe: {exec: {command: [cat, $3]}, initialDelaySeconds: 1, periodSeconds: 3, failureThreshold: 1}
EOT
}
mk ev-a bad1 /tmp/none; mk ev-a ok1 /tmp/ok; mk ev-b bad2 /tmp/none; mk ev-c ok2 /tmp/ok
```
Namespaces `ev-a`, `ev-b`, `ev-c` now hold Pods with a liveness probe, some of them failing. Print the names of Pods whose liveness check has failed, as `<namespace>/<pod>` lines, one per line, without duplicates. Use only kubectl and standard shell utilities (jq is not guaranteed on the exam).

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K4 — Name why a Pod cannot start
Namespace `dbg14`. Pod `ghost` (`busybox`) that runs the command `notexist`. Name the cause of its state from cluster data. Remove the Pod instantly, without waiting for its grace period, and prove it is gone. Then show CPU and memory usage of all nodes, highest CPU first.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K5 — A Pod killed for memory runs stably
Setup:
```bash
k create ns oom14
k -n oom14 apply -f - <<'EOT'
apiVersion: v1
kind: Pod
metadata: {name: hog}
spec:
  containers:
  - name: hog
    image: polinux/stress
    command: ["stress"]
    args: ["--vm","1","--vm-bytes","150M","--vm-hang","1"]
    resources: {limits: {memory: 10Mi}}
EOT
```
Namespace `oom14`. Pod `hog` (do not change the image) keeps restarting. Find the cause: show why and with what exit code the container last terminated (not from `logs`). Fix it so the Pod runs stably (`Running`, `RESTARTS` does not grow for 1 minute); keep the Pod name, container name, image and args. Explain in one sentence why the Pod was killed rather than exiting on its own.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K6 — A Pending Pod lands on the intended node
Setup:
```bash
k create ns sel14
k -n sel14 apply -f - <<'EOT'
apiVersion: v1
kind: Pod
metadata: {name: web}
spec:
  nodeSelector: {disk: nvme}
  containers:
  - {name: web, image: nginx}
EOT
```
Namespace `sel14`. Pod `web` (`nginx`) is stuck in `Pending`. Find the cause in the Events (quote the line). Fix it so the Pod is `Running` on node `ckad-worker`; node labels must stay untouched; keep the Pod name and image. Show the node.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — A shell beside a shell-less Pod + migrate a deprecated manifest
**(a)** Create a pod `distroless` from an image without a shell (use `nginx` but pretend it's distroless) and inspect it from inside using a `busybox` toolbox that you bring into the running pod. **(b)** You're handed [assets/day-14/old-ingress.yaml](assets/day-14/old-ingress.yaml) using the **removed** `extensions/v1beta1` Ingress API. Make it valid for the current API server.


**Verify:** the v1 manifest applies cleanly; `extensions/v1beta1` is rejected as a removed API.

## 🔴 R2 — A CronJob manifest the API server refuses
Setup:
```bash
k create ns w3d 2>/dev/null
cat > report.yaml <<'EOT'
apiVersion: batch/v1beta1
kind: CronJob
metadata: {name: report, namespace: w3d}
spec:
  schedule: "*/5 * * * *"
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers: [{name: c, image: busybox:1.36, command: [echo, report]}]
EOT
```
Namespace `w3d`. A manifest written for a very old cluster is in `report.yaml`; the API server refuses it. Quote the refusal, then make the manifest valid for this cluster and apply it.

**Verify:** the first `k apply -f report.yaml` fails with a message you can quote; afterwards `k -n w3d get cronjob report` lists the CronJob.

## 🔴 R3 — Detect dead API versions
Show how to find out, from the cluster itself, which API group/version an Ingress must use today and which versions the server serves.

**Verify:** confirms `networking.k8s.io/v1` is current and served.

## 🔴 R4 — Debug a copy with a new command
Setup: `k create ns w3d 2>/dev/null; k -n w3d run prod --image=nginx --command -- /no/such/cmd`.
Namespace `w3d`. Pod `prod` (`nginx`) won't start. Get a working throwaway copy named `prod-debug` that runs a command of your choice, leaving the original untouched.

**Verify:** `prod-debug` runs with the overridden command; `prod` is untouched.

**🧹 Cleanup:** `rm -f ~/error.log report.yaml; k delete ns w3d; k delete ns dbg14 ev-a ev-b ev-c w3d-k oom14 sel14 --ignore-not-found`
