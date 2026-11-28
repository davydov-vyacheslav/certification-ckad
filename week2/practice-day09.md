# Day 9 — Deployments: rollouts & rollbacks

> Theory: [README.md](README.md#day-9--deployments-rollouts--rollbacks)

## 🟢 G1 — Update an image and watch the rollout
Create Deployment `web` (`nginx:1.25`, 4 replicas). Update its image to `nginx:1.27` and watch the rollout complete.

**Verify:** all pods report `nginx:1.27`.

## 🟢 G2 — Status & history
Show the rollout status and revision history of `web`.

**Verify:** history lists ≥2 revisions.

## 🟢 G3 — Scale
Scale `web` to 5, then back to 2.

**Verify:** `k -n w2d get deploy web` ends at `2/2`.

## 🟡 Y1 — Undo a bad update, and batch changes into one rollout
Each revision carries a human note for the 1.27 update, view history, then **roll back to the previous revision**. Separately, **pause** the deployment, queue two changes, then **resume** so they roll out together.

**Verify:** `k -n w2d rollout history deployment/web` shows the change-causes; after `undo`, pods run the prior image; after resume, one new revision contains both changes.

## 🟡 Y2 — Return to the previous version
After updating `web` to `nginx:1.26`, **undo** to the previous revision.

**Verify:** image is back to `nginx:1.25`.

## 🟡 Y3 — Return to a chosen earlier version
Make several image changes, then roll back to **revision 1** explicitly.

**Verify:** `k -n w2d get deploy web -o jsonpath='{..image}'` matches revision 1's image.

## 🟡 Y4 — Updates add two extra pods and never drop capacity
Set `web`'s rolling-update strategy to `maxSurge: 2`, `maxUnavailable: 0`, then trigger an update and watch.

**Verify:** `k -n w2d get deploy web -o jsonpath='{.spec.strategy.rollingUpdate}'` shows the values.

## 🟡 Y5 — Several edits ship as a single rollout
Pause `web`, change the image **and** add a label, then resume — so it's a **single** rollout.

**Verify:** only one new revision is created for both changes.

## 🟡 K1 — Inspect one past version, then return to it
Namespace `rv9`. Deployment `hist` (`nginx:1.24`, 2 replicas). Update the image in sequence to `nginx:1.25`, then `nginx:1.26`, then to the nonexistent `nginx:nope`. Show what exactly revision 2 contains (not the general history table). Return the Deployment to revision 2 and show the image after that.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K2 — Roll out gently, go back, then publish
Namespace `shop9`. Deployment `shop` (`nginx:1.26`, 3 replicas). Move it to `nginx:1.27` so that during the update capacity never drops below 3 Pods and at most one extra Pod exists (an absolute number, not a percentage). Then return the Deployment to its first revision, so it runs `nginx:1.26` again. Finally make it reachable inside the cluster as Service `shop-svc` on port 80.

**Verify:** during the move to `nginx:1.27`, `k -n shop9 get deploy shop -w` never shows fewer than 3 available Pods nor more than 4 Pods in total; afterwards `k -n shop9 get deploy shop -o jsonpath='{.spec.template.spec.containers[0].image}'` prints `nginx:1.26`; `k -n shop9 rollout history deploy shop` lists the revisions; `k -n shop9 get svc shop-svc` is `ClusterIP` on port 80 and `k -n shop9 get endpointslices -l kubernetes.io/service-name=shop-svc` shows live endpoints.

## 🔴 R1 — Update without ever losing capacity
Configure `web` so that during any update the number of available replicas never drops below the desired count and at most one extra Pod exists.

**Verify:** run a normal image update and watch `k -n w2d get deploy web -w`: the number of *available* replicas never drops below 4 and the total number of Pods never exceeds 5.

## 🔴 R2 — Rescue a stuck rollout
Update `web` to a bad image `nginx:nope` (it won't pull), confirm the rollout stalls, then restore the previous working version.

**Verify:** pods healthy on the prior image.

## 🔴 R3 — Old versions are not kept forever
Make `web` keep at most 2 superseded ReplicaSets and confirm older ones are pruned.

**Verify:** at most 2 *old* (0-replica) ReplicaSets are retained.

## 🔴 R4 — Each revision carries a human note
Update `web`'s image so that the rollout history shows a human-readable reason for that revision.

**Verify:** the `CHANGE-CAUSE` column shows your message.

**🧹 Cleanup:** `k delete ns w2d; k delete ns rv9 --ignore-not-found; k delete ns shop9 --ignore-not-found`
