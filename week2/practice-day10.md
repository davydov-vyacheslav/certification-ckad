# Day 10 — Deployment strategies + Jobs & CronJobs

> Theory: [README.md](README.md#day-10--deployment-strategies--jobs--cronjobs)

## 🟢 G1 — A Job that runs to completion
Create a Job `pi` that runs `perl -Mbignum=bpi -wle 'print bpi(200)'` (image `perl:5.40`), with 3 successful completions and `backoffLimit: 2`. Confirm it completes.

**Verify:** `k get job pi` → `3/3`.

## 🟢 G2 — A simple Job
Create a Job `hello` (`busybox`) that echoes `done`.

**Verify:** logs show `done`; `COMPLETIONS 1/1`.

## 🟢 G3 — A CronJob
Create a CronJob `tick` running `date` every minute.

**Verify:** after ~1 min, `k -n w2e get jobs` shows a spawned job.

## 🟢 G4 — Job restart policy
Write a Job `once` (YAML) with `completions: 1` and the required `restartPolicy`.

**Verify:** `k -n w2e get job once` → `1/1`.

## 🟡 Y1 — Scheduled report that never overlaps, then paused
Create a CronJob `report` that runs every minute (`*/1 * * * *`), image `busybox`, command `date; echo report`, with `concurrencyPolicy: Forbid`, keeping 3 successful and 1 failed Job in history. Then **suspend** it.

**Verify:** a Job appears within ~60s and prints `report`; after suspend, `SUSPEND=True` and no new Jobs spawn.

## 🟡 Y2 — Six tasks done, two at a time
Create Job `batch` (`busybox`, `echo $(date)`) with `completions: 6`, `parallelism: 2`, `backoffLimit: 4`.

**Verify:** `k -n w2e get job batch` → `6/6`; never more than 2 pods Running at once.

## 🟡 Y3 — A task that gets cut off after 10 seconds
Create Job `slow` (`busybox`, `sleep 120`) that is killed after **10 seconds** via `activeDeadlineSeconds`.

**Verify:** the Job ends with `DeadlineExceeded` (`k -n w2e describe job slow`).

## 🟡 Y4 — Paused schedule changed and fired immediately
A CronJob `report` is `suspend: true` with schedule `@daily`. Make it run every 2 minutes and trigger one run **now**.

**Verify:** `k -n w2e get cronjob report` shows `SUSPEND False`, schedule `*/2 * * * *`; `report-now` completes.

## 🟡 Y5 — A quarter of traffic reaches the new version
With `app-stable` (Deployment, pods labelled `track=app`, 3 replicas, `nginx:1.25`) behind Service `app` (selector `track=app`), add a 1-replica canary on `nginx:1.26` so ~25% of traffic hits it — without touching the Service.

**Verify:** `k -n w2e get endpointslices -l kubernetes.io/service-name=app` lists **4** IPs (3 stable + 1 canary ≈ 25% canary).

## 🟡 K1 — Runaway scheduled runs are stopped by the cluster
Namespace `cr10`. CronJob `slowrun`, scheduled every minute, image `busybox`, command `echo start; sleep 60`. Every Job it creates must be terminated by Kubernetes itself if it runs longer than 12 seconds (the command must not do it). Retention: only the 2 latest successful and 1 latest failed Job may remain. After a couple of minutes show the termination reason of a created Job and that there is at most one failed Job.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K2 — Voluntary evictions never leave fewer than three replicas (8 min)
Namespace `w2e`. Deployment `shop` (`nginx`, 4 replicas) serves customers. While nodes are drained or Pods are evicted on purpose, at least 3 of its Pods must always remain available, however many evictions are attempted at once. Set that up for `shop` only.

**Verify:** `k -n w2e get pdb` shows the protection selecting `shop` Pods with `ALLOWED DISRUPTIONS` 1; after scaling `shop` to 3, allowed disruptions drops to 0 (`k -n w2e get pdb`), and back to 1 at 4 replicas; Pods of other Deployments are not covered.

## 🔴 R1 — A small share of traffic goes to the new version, then it takes over
**(a)** Create a Service `shop-svc` that reaches the pods of app `shop`. Create a *stable* Deployment `shop-stable` (4 replicas, `nginx:1.25`) and a *canary* Deployment `shop-canary` (1 replica, `nginx:1.27`) so that the Service spreads traffic across all 5 pods (≈20% canary). **(b)** "Promote" the canary: 4 canary replicas, stable scaled to 0.

**Verify:** `k -n w2e get endpointslices -l kubernetes.io/service-name=shop-svc` shows 5 addresses in (a) (1 of them a `nginx:1.27` pod); after (b) it shows only the 4 canary pod addresses.

## 🔴 R2 — Blue-green switch
You have `app-blue` and `app-green` Deployments (pods labelled `version=blue` / `version=green`). Service `app` currently selects `version=blue`. Cut over so that all traffic goes to green in a single atomic change.

**Verify:** after the patch, `k -n w2e get endpointslices -l kubernetes.io/service-name=app` lists green pods only.

## 🔴 R3 — Overlapping or late runs are skipped
Create a CronJob `nightly` that never runs two Jobs at the same time (a run that would overlap is skipped) and also skips any run that could not start within 30 seconds of its scheduled time.

**Verify:** with a 90s job on a 60s schedule, the next run is skipped instead of overlapping (`k -n w2e get jobs` shows no concurrent jobs).

## 🔴 R4 — Auto-clean finished Jobs
Create Job `ephemeral` (`busybox`, `echo bye`) that is removed from the cluster automatically 30 seconds after it finishes, without any manual action.

**Verify:** the Job completes, then disappears ~30s later (`k -n w2e get job ephemeral` → NotFound).

**🧹 Cleanup:** `k delete ns w2e; rm -f batch.yaml; k delete ns cr10 --ignore-not-found`
